package logging

import (
	"bufio"
	"encoding/json"
	"os"
	"path/filepath"
	"regexp"
	"sync"
	"time"
)

const (
	DefaultMaxAgeDays    = 14
	DefaultMaxTotalBytes = int64(10 * 1024 * 1024)
)

// ErrorLogRecord represents a single redacted error-only entry in errors.jsonl.
type ErrorLogRecord struct {
	Timestamp string `json:"timestamp"`
	Component string `json:"component"`
	Code      string `json:"code"`
	Message   string `json:"message"`
}

// Logger writes redacted error-only records and enforces retention bounds.
type Logger struct {
	mu            sync.Mutex
	path          string
	maxAge        time.Duration
	maxTotalBytes int64
	nowFunc       func() time.Time
}

var (
	reIPv4   = regexp.MustCompile(`\b(?:\d{1,3}\.){3}\d{1,3}\b`)
	reMAC    = regexp.MustCompile(`(?i)\b(?:[0-9a-f]{2}:){5}[0-9a-f]{2}\b`)
	reSecret = regexp.MustCompile(`(?i)(password|passphrase|secret|token|cookie|authorization|apx_session)\s*[:=]\s*\S+`)
)

// New creates a Logger rooted at logsDir/errors.jsonl.
func New(logsDir string, maxAgeDays int, maxTotalBytes int64) *Logger {
	if maxAgeDays <= 0 {
		maxAgeDays = DefaultMaxAgeDays
	}
	if maxTotalBytes <= 0 {
		maxTotalBytes = DefaultMaxTotalBytes
	}
	l := &Logger{
		path:          filepath.Join(logsDir, "errors.jsonl"),
		maxAge:        time.Duration(maxAgeDays) * 24 * time.Hour,
		maxTotalBytes: maxTotalBytes,
		nowFunc:       func() time.Time { return time.Now().UTC() },
	}
	_ = l.Prune()
	return l
}

// Redact removes passwords, tokens, IPv4 addresses, and MAC addresses from log text.
func Redact(msg string) string {
	out := reSecret.ReplaceAllString(msg, "$1=[redacted]")
	out = reMAC.ReplaceAllString(out, "[redacted-mac]")
	out = reIPv4.ReplaceAllString(out, "[redacted-ip]")
	return out
}

// Error appends a single redacted error record and prunes if retention bounds are exceeded.
func (l *Logger) Error(component, code, message string) {
	if l == nil {
		return
	}
	l.mu.Lock()
	defer l.mu.Unlock()

	if err := os.MkdirAll(filepath.Dir(l.path), 0o700); err != nil {
		return
	}
	rec := ErrorLogRecord{
		Timestamp: l.nowFunc().Format(time.RFC3339),
		Component: component,
		Code:      code,
		Message:   Redact(message),
	}
	line, err := json.Marshal(rec)
	if err != nil {
		return
	}
	line = append(line, '\n')

	f, err := os.OpenFile(l.path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return
	}
	_, _ = f.Write(line)
	_ = f.Close()

	l.pruneLocked()
}

// Prune removes expired records (>maxAge) and trims oldest entries when over maxTotalBytes.
func (l *Logger) Prune() error {
	if l == nil {
		return nil
	}
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.pruneLocked()
}

func (l *Logger) pruneLocked() error {
	info, err := os.Stat(l.path)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}

	cutoff := l.nowFunc().Add(-l.maxAge)
	f, err := os.Open(l.path)
	if err != nil {
		return err
	}
	var kept [][]byte
	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	var totalBytes int64
	dirty := false
	for scanner.Scan() {
		raw := append([]byte(nil), scanner.Bytes()...)
		var rec ErrorLogRecord
		if err := json.Unmarshal(raw, &rec); err != nil {
			dirty = true
			continue
		}
		if ts, err := time.Parse(time.RFC3339, rec.Timestamp); err == nil && ts.Before(cutoff) {
			dirty = true
			continue
		}
		raw = append(raw, '\n')
		kept = append(kept, raw)
		totalBytes += int64(len(raw))
	}
	_ = f.Close()

	if info.Size() <= l.maxTotalBytes && totalBytes <= l.maxTotalBytes && !dirty {
		return nil
	}

	for totalBytes > l.maxTotalBytes && len(kept) > 0 {
		totalBytes -= int64(len(kept[0]))
		kept = kept[1:]
		dirty = true
	}

	if !dirty {
		return nil
	}
	tmp := l.path + ".tmp"
	out, err := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	for _, line := range kept {
		if _, err := out.Write(line); err != nil {
			_ = out.Close()
			_ = os.Remove(tmp)
			return err
		}
	}
	_ = out.Close()
	return os.Rename(tmp, l.path)
}

// Path returns the log file path.
func (l *Logger) Path() string {
	return l.path
}
