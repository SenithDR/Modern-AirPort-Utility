package service

import (
	"strings"
	"testing"
)

func TestRenderSystemdUnit(t *testing.T) {
	unit := RenderSystemdUnit("/usr/local/bin/tarmac-service", "/var/lib/tarmac-service", true)
	if !strings.Contains(unit, "WantedBy=multi-user.target") {
		t.Fatal("expected system WantedBy target")
	}
	if !strings.Contains(unit, "Restart=on-failure") {
		t.Fatal("expected Restart=on-failure")
	}
	userUnit := RenderSystemdUnit("/home/me/tarmac-service", "/home/me/.local/share/tarmac-service", false)
	if !strings.Contains(userUnit, "WantedBy=default.target") {
		t.Fatal("expected user WantedBy target")
	}
}

func TestRenderLaunchdPlist(t *testing.T) {
	plist := RenderLaunchdPlist("/Applications/tarmac-service", "/Library/Application Support/TarmacService")
	if !strings.Contains(plist, DarwinServiceName) || !strings.Contains(plist, "<key>RunAtLoad</key>") || !strings.Contains(plist, "<key>KeepAlive</key>") {
		t.Fatalf("unexpected launchd plist:\n%s", plist)
	}
}
