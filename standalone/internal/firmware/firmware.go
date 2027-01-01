package firmware

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"io"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/acp"
)

const CatalogURL = "https://apsu.apple.com/version.xml"

var firmwareMagic = []byte("APPLE-FIRMWARE\x00")

// Package describes an official Apple firmware catalog entry.
type Package struct {
	Version               string `json:"version"`
	TargetModelIdentifier string `json:"targetModelIdentifier"`
	SizeBytes             int64  `json:"sizeBytes"`
	DownloadURL           string `json:"downloadURL"`
	IsNewest              bool   `json:"isNewest"`
}

// VerificationResult summarizes strict .basebinary verification output.
type VerificationResult struct {
	IsModelCompatible   bool   `json:"isModelCompatible"`
	IsIntegrityVerified bool   `json:"isIntegrityVerified"`
	ProductID           uint32 `json:"productID"`
	Version             string `json:"version,omitempty"`
	SHA256Digest        string `json:"sha256Digest"`
	Summary             string `json:"verificationSummary"`
}

// ProductID extracts the numeric product ID from a model identifier (e.g. AirPort10,115 -> 115).
func ProductID(modelIdentifier string) string {
	parts := strings.Split(modelIdentifier, ",")
	last := parts[len(parts)-1]
	if _, err := strconv.Atoi(last); err == nil {
		return last
	}
	return modelIdentifier
}

// VerifyBaseBinary strictly validates APPLE-FIRMWARE\0 magic, big-endian product ID (bytes 16..20),
// and trailing big-endian Adler-32 checksum over data[:len(data)-4].
func VerifyBaseBinary(data []byte, modelIdentifier string) VerificationResult {
	sum := sha256.Sum256(data)
	digest := hex.EncodeToString(sum[:])

	if len(data) < 40 || !bytes.Equal(data[:len(firmwareMagic)], firmwareMagic) {
		return VerificationResult{
			SHA256Digest: digest,
			Summary:      "This file is not a valid Apple AirPort firmware image (.basebinary). Do not flash this file.",
		}
	}

	pid := binary.BigEndian.Uint32(data[16:20])
	vMajorHigh := (data[20] >> 4) & 0x0F
	vMajorLow := data[20] & 0x0F
	vMinor := (data[21] >> 4) & 0x0F
	vPatch := data[21] & 0x0F
	version := ""
	if vMajorHigh <= 9 && vMajorLow <= 9 && vMinor <= 9 && vPatch <= 9 {
		version = fmt.Sprintf("%d.%d.%d", int(vMajorHigh)*10+int(vMajorLow), vMinor, vPatch)
	}

	expectedPID, err := strconv.ParseUint(ProductID(modelIdentifier), 10, 32)
	if err != nil || uint64(pid) != expectedPID {
		return VerificationResult{
			ProductID:    pid,
			Version:      version,
			SHA256Digest: digest,
			Summary:      fmt.Sprintf("This firmware image is for Apple AirPort product ID %d, which does not match %s. Do not flash this file.", pid, acp.ModelDisplayName(modelIdentifier)),
		}
	}

	body := data[:len(data)-4]
	stored := binary.BigEndian.Uint32(data[len(data)-4:])
	ok := acp.Adler32(body) == stored
	if !ok {
		return VerificationResult{
			IsModelCompatible: true,
			ProductID:         pid,
			Version:           version,
			SHA256Digest:      digest,
			Summary:           "Firmware checksum verification failed. The file may be corrupted or truncated. Do not flash this file.",
		}
	}

	return VerificationResult{
		IsModelCompatible:   true,
		IsIntegrityVerified: true,
		ProductID:           pid,
		Version:             version,
		SHA256Digest:        digest,
		Summary:             fmt.Sprintf("Firmware matches %s and passed integrity verification.", acp.ModelDisplayName(modelIdentifier)),
	}
}

var dictRe = regexp.MustCompile(`(?s)<dict>(.*?)</dict>`)

// FetchCatalog fetches and parses Apple's version.xml catalog for modelIdentifier.
func FetchCatalog(ctx context.Context, modelIdentifier string) ([]Package, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, CatalogURL, nil)
	if err != nil {
		return nil, err
	}
	client := &http.Client{Timeout: 12 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("unable to load Apple's official firmware catalog right now")
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode > 299 {
		return nil, fmt.Errorf("official firmware catalog returned status %d", resp.StatusCode)
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, 4*1024*1024))
	if err != nil {
		return nil, err
	}
	return ParseCatalogXML(body, modelIdentifier), nil
}

// Download fetches a firmware binary from downloadURL (capped at 16 MB).
func Download(ctx context.Context, downloadURL string) ([]byte, error) {
	if strings.TrimSpace(downloadURL) == "" {
		return nil, fmt.Errorf("this catalog entry does not include a download URL")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, downloadURL, nil)
	if err != nil {
		return nil, fmt.Errorf("invalid firmware download URL")
	}
	client := &http.Client{Timeout: 60 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("unable to download firmware from Apple's server")
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode > 299 {
		return nil, fmt.Errorf("Apple's server returned status %d while downloading firmware", resp.StatusCode)
	}
	data, err := io.ReadAll(io.LimitReader(resp.Body, 16*1024*1024))
	if err != nil {
		return nil, fmt.Errorf("failed while reading downloaded firmware data")
	}
	if len(data) == 0 {
		return nil, fmt.Errorf("the downloaded firmware file was empty")
	}
	return data, nil
}

// ParseCatalogXML extracts Package entries matching modelIdentifier's product ID from version.xml.
func ParseCatalogXML(xmlData []byte, modelIdentifier string) []Package {
	targetPID := ProductID(modelIdentifier)
	var out []Package
	for _, m := range dictRe.FindAllStringSubmatch(string(xmlData), -1) {
		block := m[1]
		pid := xmlStringValue(block, "productID")
		if pid != targetPID {
			continue
		}
		ver := xmlStringValue(block, "version")
		if ver == "" {
			continue
		}
		size, _ := strconv.ParseInt(xmlStringValue(block, "sizeInBytes"), 10, 64)
		loc := xmlStringValue(block, "location")
		newest := strings.Contains(block, "<key>newest</key><true/>") || strings.Contains(block, "<key>newest</key>\n\t\t\t<true/>")
		out = append(out, Package{
			Version:               ver,
			TargetModelIdentifier: modelIdentifier,
			SizeBytes:             size,
			DownloadURL:           loc,
			IsNewest:              newest,
		})
	}
	return out
}

func xmlStringValue(block, key string) string {
	re := regexp.MustCompile(`<key>` + regexp.QuoteMeta(key) + `</key>\s*<(?:string|integer)>([^<]+)</(?:string|integer)>`)
	if m := re.FindStringSubmatch(block); len(m) == 2 {
		return strings.TrimSpace(m[1])
	}
	return ""
}
