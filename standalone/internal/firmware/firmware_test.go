package firmware

import (
	"encoding/binary"
	"testing"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/acp"
)

func makeValidBaseBinary(pid uint32) []byte {
	buf := make([]byte, 128)
	copy(buf[0:15], "APPLE-FIRMWARE\x00")
	binary.BigEndian.PutUint32(buf[16:20], pid)
	buf[20] = 0x07
	buf[21] = 0x81
	sum := acp.Adler32(buf[:len(buf)-4])
	binary.BigEndian.PutUint32(buf[len(buf)-4:], sum)
	return buf
}

func TestVerifyBaseBinary(t *testing.T) {
	valid := makeValidBaseBinary(115)
	res := VerifyBaseBinary(valid, "AirPort10,115")
	if !res.IsModelCompatible || !res.IsIntegrityVerified || res.Version != "7.8.1" {
		t.Fatalf("expected valid A1392 firmware, got %+v", res)
	}

	// Corrupted checksum
	badSum := append([]byte(nil), valid...)
	badSum[40] ^= 0xFF
	res2 := VerifyBaseBinary(badSum, "AirPort10,115")
	if res2.IsIntegrityVerified {
		t.Fatal("expected checksum failure")
	}

	// Wrong product ID
	wrongPID := makeValidBaseBinary(120)
	res3 := VerifyBaseBinary(wrongPID, "AirPort10,115")
	if res3.IsModelCompatible || res3.IsIntegrityVerified {
		t.Fatal("expected product ID mismatch")
	}

	// Random non-firmware file
	res4 := VerifyBaseBinary(make([]byte, 2048), "AirPort10,115")
	if res4.IsModelCompatible || res4.IsIntegrityVerified {
		t.Fatal("expected random bytes rejected")
	}
}
