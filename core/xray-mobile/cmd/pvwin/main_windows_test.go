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
