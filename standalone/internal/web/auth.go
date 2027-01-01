package web

import (
	"crypto/rand"
	"encoding/hex"
	"net"
	"net/http"
	"sync"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
)

const (
	sessionCookieName = "apx_session"
	sessionIdleTTL    = 30 * time.Minute
	maxFailedAttempts = 5
	failureWindow     = 5 * time.Minute
	lockoutDuration   = 5 * time.Minute
)

type sessionEntry struct {
	expiresAt time.Time
}

type failState struct {
	count       int
	windowStart time.Time
	lockedUntil time.Time
}

// AuthManager handles salted scrypt login, HttpOnly session cookies, and IP rate limiting.
type AuthManager struct {
	mu       sync.Mutex
	hashHex  string
	saltHex  string
	isHTTPS  bool
	sessions map[string]sessionEntry
	failures map[string]failState
	nowFunc  func() time.Time
}

// NewAuthManager constructs an AuthManager initialized from stored scrypt credentials.
func NewAuthManager(hashHex, saltHex string, isHTTPS bool) *AuthManager {
	return &AuthManager{
		hashHex:  hashHex,
		saltHex:  saltHex,
		isHTTPS:  isHTTPS,
		sessions: map[string]sessionEntry{},
		failures: map[string]failState{},
		nowFunc:  func() time.Time { return time.Now().UTC() },
	}
}

// SetCredentials updates the active password hash and salt (used after setup or password change).
func (a *AuthManager) SetCredentials(hashHex, saltHex string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.hashHex = hashHex
	a.saltHex = saltHex
}

// CheckPassword verifies candidate password against active scrypt hash and salt.
func (a *AuthManager) CheckPassword(password string) bool {
	a.mu.Lock()
	h, s := a.hashHex, a.saltHex
	a.mu.Unlock()
	return crypto.VerifyPassword(password, h, s)
}

// Login validates password, enforces IP lockout, and issues a session cookie on success.
func (a *AuthManager) Login(w http.ResponseWriter, r *http.Request, password string) (ok bool, rateLimited bool, retryAfterSec int) {
	ip := clientIP(r)
	a.mu.Lock()
	now := a.nowFunc()
	if st, exists := a.failures[ip]; exists && st.lockedUntil.After(now) {
		rem := int(st.lockedUntil.Sub(now).Seconds())
		if rem < 1 {
			rem = 1
		}
		a.mu.Unlock()
		return false, true, rem
	}
	h, s := a.hashHex, a.saltHex
	a.mu.Unlock()

	if !crypto.VerifyPassword(password, h, s) {
		a.mu.Lock()
		st := a.failures[ip]
		if st.windowStart.IsZero() || now.Sub(st.windowStart) > failureWindow {
			st = failState{count: 1, windowStart: now}
		} else {
			st.count++
		}
		if st.count >= maxFailedAttempts {
			st.lockedUntil = now.Add(lockoutDuration)
		}
		a.failures[ip] = st
		a.mu.Unlock()
		return false, false, 0
	}

	a.mu.Lock()
	delete(a.failures, ip)
	a.mu.Unlock()
	a.IssueSession(w)
	return true, false, 0
}

// IssueSession creates a random session ID and writes the HttpOnly SameSite=Strict cookie.
func (a *AuthManager) IssueSession(w http.ResponseWriter) string {
	buf := make([]byte, 32)
	_, _ = rand.Read(buf)
	sid := hex.EncodeToString(buf)

	a.mu.Lock()
	a.sessions[sid] = sessionEntry{expiresAt: a.nowFunc().Add(sessionIdleTTL)}
	secure := a.isHTTPS
	a.mu.Unlock()

	http.SetCookie(w, &http.Cookie{
		Name:     sessionCookieName,
		Value:    sid,
		Path:     "/",
		HttpOnly: true,
		Secure:   secure,
		SameSite: http.SameSiteStrictMode,
		MaxAge:   int(sessionIdleTTL.Seconds()),
	})
	return sid
}

// Validate checks the session cookie and slides its expiration window.
func (a *AuthManager) Validate(r *http.Request) bool {
	c, err := r.Cookie(sessionCookieName)
	if err != nil || c.Value == "" {
		return false
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	entry, ok := a.sessions[c.Value]
	if !ok {
		return false
	}
	now := a.nowFunc()
	if now.After(entry.expiresAt) {
		delete(a.sessions, c.Value)
		return false
	}
	entry.expiresAt = now.Add(sessionIdleTTL)
	a.sessions[c.Value] = entry
	return true
}

// Logout invalidates the current session and clears the cookie.
func (a *AuthManager) Logout(w http.ResponseWriter, r *http.Request) {
	if c, err := r.Cookie(sessionCookieName); err == nil && c.Value != "" {
		a.mu.Lock()
		delete(a.sessions, c.Value)
		a.mu.Unlock()
	}
	a.mu.Lock()
	secure := a.isHTTPS
	a.mu.Unlock()
	http.SetCookie(w, &http.Cookie{
		Name:     sessionCookieName,
		Value:    "",
		Path:     "/",
		HttpOnly: true,
		Secure:   secure,
		SameSite: http.SameSiteStrictMode,
		MaxAge:   -1,
	})
}

func clientIP(r *http.Request) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err == nil && host != "" {
		return host
	}
	return r.RemoteAddr
}
