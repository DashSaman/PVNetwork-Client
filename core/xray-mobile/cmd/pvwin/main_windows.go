// Command pvwin is distributed beside PVNetwork and Wintun. Its only control
// interface is the inherited pipe. Closing stdin also tears down the tunnel.
package main

import (
	"encoding/json"
	"fmt"
	"github.com/pvnetwork/xray-mobile/pvxray"
	"io"
	"os"
)

type request struct {
	Action string
	Config string
}

func execute(q request) (any, bool) {
	switch q.Action {
	case "version":
		return pvxray.Version(), true
	case "validate":
		return pvxray.ValidateConfig(q.Config) == nil, true
	case "start":
		return pvxray.StartWindows(q.Config) == nil && pvxray.IsRunning(), true
	case "stop":
		return pvxray.Stop() == nil, true
	case "state":
		return pvxray.IsRunning(), true
	case "up":
		return pvxray.QueryUplink(), true
	case "down":
		return pvxray.QueryDownlink(), true
	case "reset":
		pvxray.ResetStats()
		return true, true
	case "delay":
		return pvxray.MeasureDelay("https://www.gstatic.com/generate_204"), true
	default:
		return nil, false
	}
}

func serve(input io.Reader, output io.Writer) {
	defer pvxray.Stop()
	decoder := json.NewDecoder(input)
	for {
		var q request
		if decoder.Decode(&q) != nil {
			return
		}
		result, ok := execute(q)
		if !ok {
			return
		}
		encoded, err := json.Marshal(result)
		if err != nil {
			return
		}
		if _, err = fmt.Fprintf(output, "PV1 %s\n", encoded); err != nil {
			return
		}
		if q.Action == "stop" {
			return
		}
	}
}
func main() {
	if len(os.Args) == 2 && os.Args[1] == "openvpn" {
		if openVPN(os.Stdin, os.Stdout) != nil {
			os.Exit(1)
		}
		return
	}
	serve(os.Stdin, os.Stdout)
}
