package logging

import (
	"os"
	"strings"
	"testing"
	"time"
)

func TestRedact(t *testing.T) {
	raw := "auth failed password=SuperSecret123 from 192.168.1.42 mac AA:BB:CC:DD:EE:FF token=abc123"
	got := Redact(raw)
	for _, leaked := range []string{"SuperSecret123", "192.168.1.42", "AA:BB:CC:DD:EE:FF", "abc123"} {
		if strings.Contains(got, leaked) {
			t.Fatalf("expected %q to be redacted in %q", leaked, got)
		}
	}
}

func TestPruneAgeAndSize(t *testing.T) {
	dir := t.TempDir()
	l := New(dir, 14, 250)
	now := time.Now().UTC()
	l.nowFunc = func() time.Time { return now.Add(-20 * 24 * time.Hour) }
	l.Error("acp", "OLD", "old entry that should be pruned")

	l.nowFunc = func() time.Time { return now }
	for i := 0; i < 6; i++ {
		l.Error("web", "ERR", "recent error payload for size cap test")
	}

	data, err := os.ReadFile(l.Path())
	if err != nil {
		t.Fatalf("ReadFile failed: %v", err)
	}
	content := string(data)
	if strings.Contains(content, "OLD") {
		t.Fatal("expected expired entry to be pruned")
	}
	if int64(len(data)) > 250 {
		t.Fatalf("expected log size <= 250 bytes, got %d", len(data))
	}
}
