//go:build pvpacket

package pvxray

import (
	"encoding/json"
	"errors"
	"github.com/xtls/xray-core/core"
	"github.com/xtls/xray-core/proxy/tun"
)

// StartPacket is built only with the isolated in-memory NetworkExtension TUN.
// An unexpected inbound must never create a listener inside an extension.
func StartPacket(config string) (uint64, error) {
	mu.Lock()
	defer mu.Unlock()
	var c struct{ Inbounds []struct{ Protocol string } }
	if instance != nil || len(config) > 2<<20 || json.Unmarshal([]byte(config), &c) != nil || len(c.Inbounds) != 1 || c.Inbounds[0].Protocol != "tun" {
		return 0, errors.New("invalid packet tunnel request")
	}
	started, err := core.StartInstance("json", []byte(config))
	if err != nil {
		return 0, err
	}
	id := tun.PacketSession()
	if id == 0 {
		_ = started.Close()
		return 0, errors.New("missing packet flow")
	}
	instance = started
	return id, nil
}
