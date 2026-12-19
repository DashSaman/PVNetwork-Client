package main

import (
	"strings"
	"testing"
)

func TestPipeNoLeaks(t *testing.T) {
	input := `{"Action":"validate","Config":"secret-invalid"}{"Action":"state"}{"Action":"stop"}`
	var out strings.Builder
	serve(strings.NewReader(input), &out)
	if out.String() != "PV1 false\nPV1 false\nPV1 true\n" {
		t.Fatal("unexpected response")
	}
}

func TestOpenVPNStages(t *testing.T) {
	cases := map[string]string{
		"Initialization Sequence Completed":                  "connected",
		"Initialization Sequence Completed With Errors":      "error",
		"SIGUSR1[soft,connection-reset] received":            "reconnecting",
		"AUTH: Received control message: AUTH_FAILED,secret": "error",
		"server log Initialization Sequence Completed":       "",
		"untrusted config text, secret":                      "",
	}
	for line, want := range cases {
		if vpnStage(line) != want {
			t.Fatal("wrong stage")
		}
	}
	for _, bad := range []string{"", "incomplete", "\"\"\n", "42\n"} {
		var out strings.Builder
		if openVPN(strings.NewReader(bad), &out) == nil || out.Len() != 0 {
			t.Fatal("accepted invalid request")
		}
	}
}
