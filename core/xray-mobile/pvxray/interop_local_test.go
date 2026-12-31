package pvxray

import (
	"bytes"
	"context"
	"crypto/ecdh"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"io"
	"math/big"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/xtls/xray-core/core"
	_ "github.com/xtls/xray-core/proxy/vmess/inbound"
)

type qaMap = map[string]any

// Test-only subprocess. The listener and its only possible destination are
// both loopback. The server config and disposable TLS identity stay in memory.
func TestPVIsolatedServer(t *testing.T) {
	if os.Getenv("PV_LOCAL_INTEROP_CHILD") != "yes" {
		t.Skip("child process only")
	}
	data, err := io.ReadAll(io.LimitReader(os.Stdin, 100000))
	if err != nil {
		t.Fatal(err)
	}
	instance, err := core.StartInstance("json", data)
	if err != nil {
		t.Fatal(err)
	}
	defer instance.Close()
	time.Sleep(23 * time.Second)
}

func pemLines(kind string, der []byte) []string {
	return strings.Split(strings.TrimSpace(string(pem.EncodeToMemory(&pem.Block{Type: kind, Bytes: der}))), "\n")
}

func ephemeralTLS(t *testing.T, sni string) (qaMap, qaMap) {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	template := &x509.Certificate{SerialNumber: big.NewInt(1), DNSNames: []string{sni},
		NotBefore: time.Now().Add(-1 * time.Minute), NotAfter: time.Now().Add(15 * time.Minute),
		KeyUsage: x509.KeyUsageDigitalSignature, ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}}
	cert, err := x509.CreateCertificate(rand.Reader, template, template, key.Public(), key)
	if err != nil {
		t.Fatal(err)
	}
	pk, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	crt := pemLines("CERTIFICATE", cert)
	return qaMap{"certificate": crt, "key": pemLines("PRIVATE KEY", pk)}, qaMap{"certificate": crt, "usage": "verify"}
}

func TestPVEncryptedLoopback(t *testing.T) {
	if os.Getenv("PV_REQUIRE_XRAY_FIXTURES") != "1" {
		t.Skip("needs Dart synthetic fixtures")
	}
	for _, file := range []string{"vless-ws-tls", "vmess-ws-tls", "trojan-tls", "trojan-xhttp", "shadowsocks-aead", "hysteria2", "wireguard", "https-connect", "socks-tls"} {
		t.Run(file, func(t *testing.T) { exerciseLocal(t, file) })
	}
}

func exerciseLocal(t *testing.T, file string) {
	t.Helper()
	dir := "config-fixtures"
	udp := file == "hysteria2" || file == "wireguard"
	if udp || file == "https-connect" || file == "socks-tls" || file == "trojan-xhttp" {
		dir = "extra-fixtures"
	}
	raw, err := os.ReadFile(filepath.Join("..", dir, file+".json"))
	if err != nil {
		t.Fatal(err)
	}
	var input qaMap
	if err = json.Unmarshal(raw, &input); err != nil {
		t.Fatal(err)
	}
	outbound := input["outbounds"].([]any)[0].(qaMap)
	proto := outbound["protocol"].(string)
	opts := outbound["settings"].(qaMap)
	stream, _ := outbound["streamSettings"].(qaMap)
	serverStream := qaMap{}
	if stream != nil {
		serverStream = qaMap{"method": stream["method"], "security": stream["security"]}
	}
	if stream["security"] == "tls" {
		c := stream["tlsSettings"].(qaMap)
		if c["allowInsecure"] == true {
			t.Fatal("fixture must verify certificates")
		}
		identity, trust := ephemeralTLS(t, c["serverName"].(string))
		c["disableSystemRoot"] = true
		c["certificates"] = []any{trust}
		serverStream["tlsSettings"] = qaMap{"certificates": []any{identity}}
		if ws, ok := stream["wsSettings"].(qaMap); ok {
			serverStream["wsSettings"] = qaMap{"path": ws["path"]}
		}
		if file == "trojan-xhttp" {
			serverStream["xhttpSettings"] = qaMap{"path": "/pvtest", "mode": "auto"}
		}
	}
	var auth qaMap
	switch proto {
	case "http", "socks":
		if stream["security"] != "tls" {
			t.Fatal("missing TLS")
		}
		auth = qaMap{"accounts": []any{qaMap{"user": opts["user"], "pass": opts["pass"]}}}
		if proto == "socks" {
			auth["auth"] = "password"
		} else {
			serverStream["tlsSettings"].(qaMap)["alpn"] = []string{"http/1.1"}
		}
	case "vless":
		auth = qaMap{"decryption": "none", "clients": []any{qaMap{"id": opts["id"]}}}
	case "vmess":
		auth = qaMap{"clients": []any{qaMap{"id": opts["id"]}}}
	case "trojan":
		auth = qaMap{"clients": []any{qaMap{"password": opts["password"]}}}
	case "shadowsocks":
		auth = qaMap{"method": opts["method"], "password": opts["password"], "network": "tcp"}
	case "hysteria":
		serverStream["tlsSettings"].(qaMap)["alpn"] = []string{"h3"}
		serverStream["hysteriaSettings"] = qaMap{"version": 2}
		auth = qaMap{"version": 2, "clients": []any{qaMap{"auth": stream["hysteriaSettings"].(qaMap)["auth"]}}}
	case "wireguard":
		if opts["noKernelTun"] != true {
			t.Fatal("isolated userspace network stack required")
		}
		server, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		client, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		b64 := base64.StdEncoding.EncodeToString
		opts["secretKey"] = b64(client.Bytes())
		peer := opts["peers"].([]any)[0].(qaMap)
		peer["publicKey"] = b64(server.PublicKey().Bytes())
		auth = qaMap{"secretKey": b64(server.Bytes()), "address": []string{"10.77.0.1/32"}, "noKernelTun": true,
			"peers": []any{qaMap{"publicKey": b64(client.PublicKey().Bytes()), "allowedIPs": []string{"10.77.0.2/32"}}}}
	default:
		t.Fatal("unexpected protocol")
	}
	var hits atomic.Int64
	target := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/proof/"+file {
			http.Error(w, "bad request", 400)
			return
		}
		hits.Add(1)
		w.WriteHeader(http.StatusNoContent)
	}))
	defer target.Close()
	dest := target.Listener.Addr().String()
	if !strings.HasPrefix(dest, "127.0.0.1:") {
		t.Fatal("test destination must stay local")
	}
	port := freeLoopbackPort(t)
	if udp {
		p, err := net.ListenPacket("udp4", "127.0.0.1:0")
		if err != nil {
			t.Fatal(err)
		}
		port = p.LocalAddr().(*net.UDPAddr).Port
		p.Close()
	}
	if proto == "wireguard" {
		opts["peers"].([]any)[0].(qaMap)["endpoint"] = fmt.Sprintf("127.0.0.1:%d", port)
	} else {
		opts["address"] = "127.0.0.1"
		opts["port"] = port
	}
	serverConfig := qaMap{
		"log":       qaMap{"loglevel": "warning"},
		"inbounds":  []any{qaMap{"listen": "127.0.0.1", "port": port, "protocol": proto, "settings": auth, "streamSettings": serverStream}},
		"outbounds": []any{qaMap{"protocol": "freedom", "settings": qaMap{"redirect": dest, "finalRules": []any{qaMap{"action": "allow", "ip": []string{"127.0.0.1/32"}}}}}},
	}
	data, err := json.Marshal(serverConfig)
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	exe, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	child := exec.CommandContext(ctx, exe, "-test.run=^TestPVIsolatedServer$")
	child.Env = append(os.Environ(), "PV_LOCAL_INTEROP_CHILD=yes")
	child.Stdin = bytes.NewReader(data)
	var logs bytes.Buffer
	child.Stdout = &logs
	child.Stderr = &logs
	if err := child.Start(); err != nil {
		t.Fatal(err)
	}
	defer func() {
		cancel()
		_ = child.Wait()
		if t.Failed() {
			t.Log(logs.String())
		}
	}()
	ready := udp
	if udp {
		time.Sleep(500 * time.Millisecond)
	}
	for i := 0; !ready && i < 42; i++ {
		c, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 90*time.Millisecond)
		if err == nil {
			c.Close()
			ready = true
			break
		}
		time.Sleep(40 * time.Millisecond)
	}
	if !ready {
		t.Fatal("local peer never listened")
	}
	payload, err := json.Marshal(qaMap{"log": qaMap{"loglevel": "warning"}, "outbounds": []any{outbound}})
	if err != nil {
		t.Fatal(err)
	}
	client, err := core.StartInstance("json", payload)
	if err != nil {
		t.Fatal(err)
	}
	defer client.Close()
	// The proxy server maps this unbound destination back to the fixed
	// httptest listener. Direct fallback cannot reach it at the tested URL.
	probeURL := "http://127.0.0.1:1/proof/" + file
	if proto == "wireguard" {
		probeURL = "http://10.77.0.1:18443/proof/" + file
	}
	if measureDelayThroughInstance(client, probeURL, http.StatusNoContent) < 0 || hits.Load() != 1 {
		t.Fatalf("%s: wrong data path, receiver saw %d requests", proto, hits.Load())
	}
	t.Log("verified local request and response for", file)
}
