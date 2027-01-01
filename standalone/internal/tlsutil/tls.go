package tlsutil

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/pem"
	"errors"
	"fmt"
	"math/big"
	"net"
	"os"
	"path/filepath"
	"time"
)

// CertMetadata describes non-sensitive information about an active TLS certificate.
type CertMetadata struct {
	Subject   string `json:"tlsCertSubject"`
	ExpiresAt string `json:"tlsCertExpiresAt"`
}

// LoadOrGenerateSelfSigned loads existing self-signed cert/key in tlsDir or creates a new ECDSA P-256 pair.
func LoadOrGenerateSelfSigned(tlsDir string) (tls.Certificate, CertMetadata, error) {
	if err := os.MkdirAll(tlsDir, 0o700); err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not create TLS directory: %w", err)
	}
	certPath := filepath.Join(tlsDir, "server.crt")
	keyPath := filepath.Join(tlsDir, "server.key")

	if _, err := os.Stat(certPath); err == nil {
		if _, kerr := os.Stat(keyPath); kerr == nil {
			cert, meta, lerr := LoadAndValidateCustom(certPath, keyPath)
			if lerr == nil {
				if exp, perr := time.Parse(time.RFC3339, meta.ExpiresAt); perr == nil && time.Until(exp) > 7*24*time.Hour {
					return cert, meta, nil
				}
			}
		}
	}

	priv, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not generate private key: %w", err)
	}
	serial, err := rand.Int(rand.Reader, new(big.Int).Lsh(big.NewInt(1), 128))
	if err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not generate certificate serial: %w", err)
	}

	now := time.Now().UTC()
	dnsNames := []string{"localhost"}
	if host, err := os.Hostname(); err == nil && host != "" {
		dnsNames = append(dnsNames, host)
	}
	ipAddrs := []net.IP{net.ParseIP("127.0.0.1"), net.ParseIP("::1")}
	if addrs, err := net.InterfaceAddrs(); err == nil {
		for _, a := range addrs {
			if ipNet, ok := a.(*net.IPNet); ok && !ipNet.IP.IsLoopback() {
				ipAddrs = append(ipAddrs, ipNet.IP)
			}
		}
	}

	tmpl := x509.Certificate{
		SerialNumber: serial,
		Subject: pkix.Name{
			CommonName:   "Tarmac Standalone Service",
			Organization: []string{"Tarmac Local HTTPS"},
		},
		NotBefore:             now.Add(-5 * time.Minute),
		NotAfter:              now.Add(365 * 24 * time.Hour),
		KeyUsage:              x509.KeyUsageDigitalSignature | x509.KeyUsageKeyEncipherment,
		ExtKeyUsage:           []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
		BasicConstraintsValid: true,
		DNSNames:              dnsNames,
		IPAddresses:           ipAddrs,
	}

	derBytes, err := x509.CreateCertificate(rand.Reader, &tmpl, &tmpl, &priv.PublicKey, priv)
	if err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not create self-signed certificate: %w", err)
	}
	keyDER, err := x509.MarshalECPrivateKey(priv)
	if err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not encode private key: %w", err)
	}

	certPEM := pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: derBytes})
	keyPEM := pem.EncodeToMemory(&pem.Block{Type: "EC PRIVATE KEY", Bytes: keyDER})

	if err := os.WriteFile(certPath, certPEM, 0o600); err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not save certificate: %w", err)
	}
	if err := os.WriteFile(keyPath, keyPEM, 0o600); err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("could not save private key: %w", err)
	}

	return LoadAndValidateCustom(certPath, keyPath)
}

// LoadAndValidateCustom reads and verifies a custom PEM certificate and private key pair.
func LoadAndValidateCustom(certPath, keyPath string) (tls.Certificate, CertMetadata, error) {
	if certPath == "" || keyPath == "" {
		return tls.Certificate{}, CertMetadata{}, errors.New("certificate path and private key path are required")
	}
	cert, err := tls.LoadX509KeyPair(certPath, keyPath)
	if err != nil {
		return tls.Certificate{}, CertMetadata{}, fmt.Errorf("certificate and private key could not be loaded or do not match: %w", err)
	}
	var meta CertMetadata
	if len(cert.Certificate) > 0 {
		if leaf, perr := x509.ParseCertificate(cert.Certificate[0]); perr == nil {
			cert.Leaf = leaf
			meta.Subject = leaf.Subject.CommonName
			if meta.Subject == "" {
				meta.Subject = leaf.Subject.String()
			}
			meta.ExpiresAt = leaf.NotAfter.UTC().Format(time.RFC3339)
		}
	}
	return cert, meta, nil
}
