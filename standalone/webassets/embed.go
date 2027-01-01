package webassets

import (
	"embed"
	"encoding/base64"
	"strings"
)

//go:embed index.html manifest.webmanifest sw.js icon.svg AppIcon-180.png
var FS embed.FS

// IconDataURI returns the embedded 180x180 PNG icon as a base64 data URI.
func IconDataURI() string {
	data, err := FS.ReadFile("AppIcon-180.png")
	if err != nil || len(data) == 0 {
		return "/icon.svg"
	}
	return "data:image/png;base64," + base64.StdEncoding.EncodeToString(data)
}

// IndexHTML returns the Liquid Glass Web UI HTML with the embedded icon data URI injected.
func IndexHTML() []byte {
	raw, err := FS.ReadFile("index.html")
	if err != nil {
		return []byte("<!DOCTYPE html><html><body>Tarmac asset missing</body></html>")
	}
	out := strings.ReplaceAll(string(raw), "__TARMAC_ICON_URI__", IconDataURI())
	return []byte(out)
}

// MustReadFile reads an embedded asset by filename.
func MustReadFile(name string) []byte {
	b, err := FS.ReadFile(name)
	if err != nil {
		return nil
	}
	return b
}
