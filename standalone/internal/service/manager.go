package service

import (
	"fmt"
	"strings"
)

const (
	LinuxServiceName  = "tarmac-service"
	DarwinServiceName = "com.tarmac.service"
	WindowsSvcName    = "TarmacService"
)

// InstallationState describes the current native OS background service registration.
type InstallationState struct {
	Installed   bool   `json:"installed"`
	Scope       string `json:"scope"` // "system", "user", or "none"
	ServiceName string `json:"serviceName"`
	Running     bool   `json:"running"`
	AutoStart   bool   `json:"autoStart"`
	UnitPath    string `json:"unitPath"`
	Message     string `json:"message"`
}

// Manager provides cross-platform native OS background service lifecycle operations.
type Manager interface {
	Install(exePath, dataDir string, systemScope bool) (InstallationState, error)
	Uninstall(systemScope bool) error
	Start(systemScope bool) error
	Stop(systemScope bool) error
	Restart(systemScope bool) error
	Status(systemScope bool) (InstallationState, error)
}

// RenderSystemdUnit renders a systemd unit file configured for boot auto-start and restart-on-failure.
func RenderSystemdUnit(exePath, dataDir string, systemScope bool) string {
	wantedBy := "default.target"
	if systemScope {
		wantedBy = "multi-user.target"
	}
	return fmt.Sprintf(`[Unit]
Description=Tarmac AirPort Express Standalone Service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=%s run --non-interactive --data-dir %s
Restart=on-failure
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=%s
`, quoteSystemd(exePath), quoteSystemd(dataDir), wantedBy)
}

// RenderLaunchdPlist renders a macOS launchd plist configured for automatic start and restart.
func RenderLaunchdPlist(exePath, dataDir string) string {
	return fmt.Sprintf(`<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>%s</string>
  <key>ProgramArguments</key>
  <array>
    <string>%s</string>
    <string>run</string>
    <string>--non-interactive</string>
    <string>--data-dir</string>
    <string>%s</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
</dict>
</plist>
`, DarwinServiceName, xmlEscape(exePath), xmlEscape(dataDir))
}

func quoteSystemd(s string) string {
	if strings.ContainsAny(s, " \t") {
		return `"` + strings.ReplaceAll(s, `"`, `\"`) + `"`
	}
	return s
}

func xmlEscape(s string) string {
	r := strings.NewReplacer("&", "&amp;", "<", "&lt;", ">", "&gt;", `"`, "&quot;")
	return r.Replace(s)
}
