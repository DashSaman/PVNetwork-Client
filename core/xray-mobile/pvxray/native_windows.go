package pvxray

import (
	"errors"
	"github.com/xtls/xray-core/core"
)

// Windows creates its own Wintun adapter. No Android file descriptor is used.
func StartWindows(config string) error {
	mu.Lock()
	defer mu.Unlock()
	if instance != nil {
		return errors.New("already running")
	}
	started, err := core.StartInstance("json", []byte(config))
	if err != nil {
		return err
	}
	instance = started
	return nil
}
