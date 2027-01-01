//go:build linux

package service

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

type linuxManager struct{}

// NewManager returns the Linux systemd service manager.
func NewManager() Manager {
	return &linuxManager{}
}

func unitPath(systemScope bool) string {
	if systemScope {
		return "/etc/systemd/system/" + LinuxServiceName + ".service"
	}
	home, _ := os.UserHomeDir()
	return filepath.Join(home, ".config", "systemd", "user", LinuxServiceName+".service")
}

func systemctlArgs(systemScope bool, args ...string) []string {
	if systemScope {
		return args
	}
	return append([]string{"--user"}, args...)
}

func (m *linuxManager) Install(exePath, dataDir string, systemScope bool) (InstallationState, error) {
	if systemScope && os.Geteuid() != 0 {
		return InstallationState{}, errors.New("system-wide installation requires root privileges; re-run with sudo or use --user")
	}
	path := unitPath(systemScope)
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return InstallationState{}, fmt.Errorf("could not create systemd unit directory: %w", err)
	}
	if err := os.WriteFile(path, []byte(RenderSystemdUnit(exePath, dataDir, systemScope)), 0o644); err != nil {
		return InstallationState{}, fmt.Errorf("could not write systemd unit file: %w", err)
	}
	_ = exec.Command("systemctl", systemctlArgs(systemScope, "daemon-reload")...).Run()
	if err := exec.Command("systemctl", systemctlArgs(systemScope, "enable", "--now", LinuxServiceName+".service")...).Run(); err != nil {
		return InstallationState{}, fmt.Errorf("could not enable and start systemd service: %w", err)
	}
	return m.Status(systemScope)
}

func (m *linuxManager) Uninstall(systemScope bool) error {
	_ = exec.Command("systemctl", systemctlArgs(systemScope, "disable", "--now", LinuxServiceName+".service")...).Run()
	path := unitPath(systemScope)
	if err := os.Remove(path); err != nil && !os.IsNotExist(err) {
		return err
	}
	_ = exec.Command("systemctl", systemctlArgs(systemScope, "daemon-reload")...).Run()
	return nil
}

func (m *linuxManager) Start(systemScope bool) error {
	return exec.Command("systemctl", systemctlArgs(systemScope, "start", LinuxServiceName+".service")...).Run()
}

func (m *linuxManager) Stop(systemScope bool) error {
	return exec.Command("systemctl", systemctlArgs(systemScope, "stop", LinuxServiceName+".service")...).Run()
}

func (m *linuxManager) Restart(systemScope bool) error {
	return exec.Command("systemctl", systemctlArgs(systemScope, "restart", LinuxServiceName+".service")...).Run()
}

func (m *linuxManager) Status(systemScope bool) (InstallationState, error) {
	path := unitPath(systemScope)
	_, err := os.Stat(path)
	installed := err == nil
	scope := "none"
	if installed {
		if systemScope {
			scope = "system"
		} else {
			scope = "user"
		}
	}
	running := false
	autoStart := false
	if installed {
		out, _ := exec.Command("systemctl", systemctlArgs(systemScope, "is-active", LinuxServiceName+".service")...).Output()
		running = strings.TrimSpace(string(out)) == "active"
		enOut, _ := exec.Command("systemctl", systemctlArgs(systemScope, "is-enabled", LinuxServiceName+".service")...).Output()
		autoStart = strings.TrimSpace(string(enOut)) == "enabled"
	}
	msg := "Service is not installed."
	if installed && running {
		msg = "Service is installed and running."
	} else if installed {
		msg = "Service is installed and stopped."
	}
	return InstallationState{
		Installed:   installed,
		Scope:       scope,
		ServiceName: LinuxServiceName,
		Running:     running,
		AutoStart:   autoStart,
		UnitPath:    path,
		Message:     msg,
	}, nil
}
