package pvxray

import (
	"context"
	"net"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

func TestResponseClockIgnoresConnectionSetup(t *testing.T) {
	peer := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		time.Sleep(20 * time.Millisecond)
		w.WriteHeader(http.StatusNoContent)
	}))
	defer peer.Close()
	client := peer.Client()
	client.Timeout = 5 * time.Second
	client.Transport.(*http.Transport).DialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
		time.Sleep(350 * time.Millisecond)
		return (&net.Dialer{}).DialContext(ctx, network, addr)
	}
	req, err := http.NewRequest(http.MethodGet, peer.URL, nil)
	if err != nil {
		t.Fatal(err)
	}
	start := time.Now()
	ms := timedResponse(client, req, http.StatusNoContent)
	if ms < 15 || time.Since(start).Milliseconds()-ms < 320 {
		t.Fatalf("request=%dms, elapsed=%v", ms, time.Since(start))
	}
	t.Logf("HTTPS response=%dms, total with connection=%v", ms, time.Since(start))
}
