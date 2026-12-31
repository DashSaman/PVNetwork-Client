//go:build pvpacket && darwin && cgo

package main

// #include <stdint.h>
import "C"

import (
	"encoding/json"
	"github.com/pvnetwork/xray-mobile/pvxray"
	"github.com/xtls/xray-core/proxy/tun"
	"runtime/debug"
	"unsafe"
)

func main() {}

//export PVStart
func PVStart(data unsafe.Pointer, n C.int) C.uint64_t {
	if n < 1 || n > 2<<20 || data == nil {
		return 0
	}
	debug.SetMemoryLimit(28 << 20)
	raw := C.GoStringN((*C.char)(data), n)
	var request struct{ PvPpp string }
	if json.Unmarshal([]byte(raw), &request) != nil || pvxray.IsRunning() || pvxray.RunningPPP() {
		return 0
	}
	start := pvxray.StartPacket
	if request.PvPpp != "" {
		start = pvxray.StartPPPFlow
	}
	id, err := start(raw)
	if err != nil {
		return 0
	}
	return C.uint64_t(id)
}

//export PVStop
func PVStop() { pvxray.StopPPP(); _ = pvxray.Stop() }

//export PVAddress
func PVAddress(id C.uint64_t, dns C.int) C.uint32_t {
	return C.uint32_t(pvxray.PPPAddress(uint64(id), dns != 0))
}

//export PVInput
func PVInput(id C.uint64_t, data unsafe.Pointer, n C.int) C.int {
	if n <= 0 || n > 1500 || data == nil {
		return 0
	}
	packet := unsafe.Slice((*byte)(data), int(n))
	if uint64(id)>>63 != 0 {
		if pvxray.PPPInput(uint64(id), packet) {
			return 1
		}
		return 0
	}
	if tun.PacketInput(uint64(id), packet) {
		return 1
	}
	return 0
}

//export PVOutput
func PVOutput(id C.uint64_t, data unsafe.Pointer, n C.int) C.int {
	if n < 1500 || n > 65536 || data == nil {
		return -1
	}
	buf := unsafe.Slice((*byte)(data), int(n))
	if uint64(id)>>63 != 0 {
		return C.int(pvxray.PPPOutput(uint64(id), buf))
	}
	return C.int(tun.PacketOutput(uint64(id), buf))
}

//export PVUp
func PVUp() C.int64_t { return C.int64_t(pvxray.QueryUplink()) }

//export PVDown
func PVDown() C.int64_t { return C.int64_t(pvxray.QueryDownlink()) }

//export PVReset
func PVReset() { pvxray.ResetStats() }

//export PVProbe
func PVProbe() C.int64_t {
	return C.int64_t(pvxray.MeasureDelay("https://www.gstatic.com/generate_204"))
}
