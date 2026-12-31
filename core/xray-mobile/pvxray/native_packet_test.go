//go:build pvpacket

package pvxray

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"net"
	"testing"
	"time"

	"github.com/xtls/xray-core/proxy/tun"
	"gvisor.dev/gvisor/pkg/tcpip/checksum"
)

func packetFixture(payload []byte, ipv6 bool) []byte {
	offset := 20
	if ipv6 {
		offset = 40
	}
	p := make([]byte, offset+8+len(payload))
	put := binary.BigEndian.PutUint16
	if !ipv6 {
		p[0], p[8], p[9] = 0x45, 64, 17
		put(p[2:], uint16(len(p)))
		copy(p[12:], []byte{198, 18, 0, 2, 192, 0, 2, 1})
		put(p[10:], ^checksum.Checksum(p[:20], 0))
	} else {
		p[0], p[6], p[7] = 0x60, 17, 64
		put(p[4:], uint16(len(p)-40))
		copy(p[8:], net.ParseIP("fd42:7076:6e65::2").To16())
		copy(p[24:], net.ParseIP("2001:db8::1").To16())
	}
	udp := p[offset:]
	put(udp, 36000)
	put(udp[2:], 31010)
	put(udp[4:], uint16(len(udp)))
	copy(udp[8:], payload)
	if ipv6 {
		sum := checksum.Checksum(p[8:40], 0)
		sum = checksum.Checksum([]byte{0, 17, 0, byte(len(udp))}, sum)
		put(udp[6:], ^checksum.Checksum(udp, sum))
	}
	return p
}

func TestPacketFlow(t *testing.T) {
	listener, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	config := fmt.Sprintf(`{"log":{"loglevel":"none"},"inbounds":[{"tag":"tun-in","protocol":"tun","settings":{"name":"pvpacket","mtu":1500}}],"outbounds":[{"protocol":"freedom","tag":"proof","settings":{"redirect":"%s","finalRules":[{"action":"allow","ip":["127.0.0.1/32"]}]}}]}`, listener.LocalAddr())
	if id, err := StartPacket(`{"inbounds":[{"protocol":"socks"}]}`); err == nil || id != 0 {
		t.Fatal("listener accepted")
	}
	var previous uint64
	for cycle := 0; cycle < 3; cycle++ {
		id, err := StartPacket(config)
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { _ = Stop() })
		if id == 0 || id == previous || !IsRunning() {
			t.Fatal("missing or reused session")
		}
		if tun.PacketInput(previous, packetFixture([]byte("stale"), false)) || tun.PacketInput(id, []byte{0}) || tun.PacketInput(id, make([]byte, 1501)) {
			t.Fatal("invalid packet accepted")
		}
		if _, err := StartPacket(config); err == nil {
			t.Fatal("duplicate start accepted")
		}
		for _, v6 := range []bool{false, true} {
			payload := []byte(fmt.Sprintf("PV-local-%d-v6-%t", cycle, v6))
			if !tun.PacketInput(id, packetFixture(payload, v6)) {
				t.Fatal("injection rejected")
			}
			_ = listener.SetDeadline(time.Now().Add(4 * time.Second))
			buf := make([]byte, 2048)
			n, remote, err := listener.ReadFromUDP(buf)
			if err != nil || !bytes.Equal(buf[:n], payload) {
				t.Fatalf("outbound IPv6=%t: %v", v6, err)
			}
			reply := append([]byte("reply-"), payload...)
			if _, err = listener.WriteToUDP(reply, remote); err != nil {
				t.Fatal(err)
			}
			done := make(chan int, 1)
			go func() { done <- tun.PacketOutput(id, buf) }()
			select {
			case n := <-done:
				offset := 28
				if v6 {
					offset = 48
				}
				if n != offset+len(reply) || !bytes.Equal(buf[offset:n], reply) || binary.BigEndian.Uint16(buf[offset-6:]) != 36000 {
					t.Fatalf("bad inbound IPv6=%t length %d", v6, n)
				}
			case <-time.After(4 * time.Second):
				t.Fatal("no reply from packet flow")
			}
		}
		blocked := make(chan int, 1)
		go func() { blocked <- tun.PacketOutput(id, make([]byte, 1500)) }()
		if err := Stop(); err != nil {
			t.Fatal(err)
		}
		select {
		case n := <-blocked:
			if n != 0 {
				t.Fatal("packet after stop")
			}
		case <-time.After(time.Second):
			t.Fatal("blocked reader survived stop")
		}
		if IsRunning() || tun.PacketSession() != 0 {
			t.Fatal("session survived stop")
		}
		t.Logf("cycle %d IPv4 and IPv6 UDP loopback passed, queue closed", cycle+1)
		previous = id
	}
}
