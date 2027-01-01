//go:build darwin

package service

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

type darwinManager struct{}

// NewManager returns the macOS launchd service manager.
func NewManager() Manager {
	return &darwinManager{}
}

func plistPath(systemScope bool) string {
	if systemScope {
		return "/Library/LaunchDaemons/" + DarwinServiceName + ".plist"
	}
	home, _ := os.UserHomeDir()
	return filepath.Join(home, "Library", "LaunchAgents", DarwinServiceName+".plist")
}

func (m *darwinManager) Install(exePath, dataDir string, systemScope bool) (InstallationState, error) {
	if systemScope && os.Geteuid() != 0 {
		return InstallationState{}, errors.New("system-wide installation requires administrator privileges; re-run with sudo or use --user")
	}
	path := plistPath(systemScope)
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return InstallationState{}, fmt.Errorf("could not create launchd directory: %w", err)
	}
	if err := os.WriteFile(path, []byte(RenderLaunchdPlist(exePath, dataDir)), 0o644); err != nil {
		return InstallationState{}, fmt.Errorf("could not write launchd plist: %w", err)
	}
	_ = exec.Command("launchctl", "unload", path).Run()
	if err := exec.Command("launchctl", "load", "-w", path).Run(); err != nil {
		return InstallationState{}, fmt.Errorf("could not load launchd service: %w", err)
	}
	return m.Status(systemScope)
}

func (m *darwinManager) Uninstall(systemScope bool) error {
	path := plistPath(systemScope)
	_ = exec.Command("launchctl", "unload", "-w", path).Run()
	if err := os.Remove(path); err != nil && !os.IsNotExist(err) {
		return err
	}
	return nil
}

func (m *darwinManager) Start(systemScope bool) error {
	path := plistPath(systemScope)
	if err := exec.Command("launchctl", "start", DarwinServiceName).Run(); err != nil {
		return exec.Command("launchctl", "load", "-w", path).Run()
	}
	return nil
}

func (m *darwinManager) Stop(systemScope bool) error {
	return exec.Command("launchctl", "stop", DarwinServiceName).Run()
}

func (m *darwinManager) Restart(systemScope bool) error {
	_ = m.Stop(systemScope)
	return m.Start(systemScope)
}

func (m *darwinManager) Status(systemScope bool) (InstallationState, error) {
	path := plistPath(systemScope)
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
	if installed {
		out, _ := exec.Command("launchctl", "list").Output()
		running = strings.Contains(string(out), DarwinServiceName)
	}
	msg := "Service is not installed."
	if installed && running {
		msg = "Service is installed and loaded."
	} else if installed {
		msg = "Service is installed and stopped."
	}
	return InstallationState{
		Installed:   installed,
		Scope:       scope,
		ServiceName: DarwinServiceName,
		Running:     running,
		AutoStart:   installed,
		UnitPath:    path,
		Message:     msg,
	}, nil
}
