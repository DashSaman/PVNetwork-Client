package main

import (
	"bufio"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"

	"golang.org/x/sys/windows"
)

// Keep the child under the lifetime of the Flutter stdin pipe. Neither
// command-line arguments nor temporary files carry a profile or password.
func openVPN(input io.Reader, output io.Writer) error {
	r := bufio.NewReader(input)
	var config string
	first, err := io.ReadAll(io.LimitReader(&firstLine{r: r}, 8<<20))
	if err != nil || len(first) == 0 || first[len(first)-1] != '\n' ||
		json.Unmarshal(first, &config) != nil || config == "" {
		return fmt.Errorf("invalid input")
	}
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	nonce := make([]byte, 16)
	if _, err = rand.Read(nonce); err != nil {
		return err
	}
	name := "PVNetworkStop-" + hex.EncodeToString(nonce)
	wide, err := windows.UTF16PtrFromString(name)
	if err != nil {
		return err
	}
	event, err := windows.CreateEvent(nil, 1, 0, wide)
	if err != nil {
		return err
	}
	defer windows.CloseHandle(event)
	dir := filepath.Join(filepath.Dir(exe), "openvpn")
	cmd := exec.Command(filepath.Join(dir, "openvpn.exe"), "--config", "stdin",
		"--disable-dco", "--windows-driver", "wintun", "--service", name, "0",
		"--script-security", "1", "--verb", "3", "--suppress-timestamps")
	cmd.Dir = dir
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	cmd.Stdin = strings.NewReader(config)
	reader, writer := io.Pipe()
	cmd.Stdout = writer
	cmd.Stderr = writer
	if err = cmd.Start(); err != nil {
		reader.Close()
		writer.Close()
		return err
	}
	defer reader.Close()
	// Any further input or parent EOF means stop this exact child.
	go func() { _, _ = r.ReadByte(); _ = windows.SetEvent(event) }()
	done := make(chan error, 1)
	go func() { err := cmd.Wait(); _ = writer.Close(); done <- err }()
	scan := bufio.NewScanner(reader)
	scan.Buffer(make([]byte, 4096), 1<<20)
	for scan.Scan() {
		if stage := vpnStage(scan.Text()); stage != "" {
			if _, err = fmt.Fprintln(output, stage); err != nil {
				_ = windows.SetEvent(event)
			}
		}
	}
	if scan.Err() != nil {
		_ = windows.SetEvent(event)
		_ = reader.Close()
	}
	return <-done
}

// Split the first JSON line without reading ahead past the stop signal.
type firstLine struct {
	r        *bufio.Reader
	complete bool
}

func (line *firstLine) Read(p []byte) (int, error) {
	if line.complete {
		return 0, io.EOF
	}
	for i := range p {
		c, err := line.r.ReadByte()
		if err != nil {
			return i, err
		}
		p[i] = c
		if c == '\n' {
			line.complete = true
			return i + 1, nil
		}
	}
	return len(p), nil
}

func vpnStage(line string) string {
	switch {
	case line == "Initialization Sequence Completed":
		return "connected"
	case strings.HasPrefix(line, "SIGUSR1["), strings.HasPrefix(line, "Restart pause,"):
		return "reconnecting"
	case strings.HasPrefix(line, "AUTH: Received control message: AUTH_FAILED"),
		strings.HasPrefix(line, "Initialization Sequence Completed With Errors"),
		strings.HasPrefix(line, "Exiting due to fatal error"):
		return "error"
	}
	return ""
}
