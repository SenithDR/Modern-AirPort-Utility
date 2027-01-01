package acp

import (
	"crypto/aes"
	"crypto/rand"
	"crypto/sha1"
	"encoding/binary"
	"errors"
	"fmt"
	"math/big"

	"golang.org/x/crypto/pbkdf2"
)

var (
	srpRequestSalt = []byte{
		0xF0, 0x72, 0xFA, 0x3F, 0x66, 0xB4, 0x10, 0xA1,
		0x35, 0xFA, 0xE8, 0xE6, 0xD1, 0xD4, 0x3D, 0x5F,
	}
	srpResponseSalt = []byte{
		0xBD, 0x06, 0x82, 0xC9, 0xFE, 0x79, 0x32, 0x5B,
		0xC7, 0x36, 0x55, 0xF4, 0x17, 0x4B, 0x99, 0x6C,
	}
)

// MGF1SHA1 matches AppleSRP's SHA-1 mask generation function.
func MGF1SHA1(seed []byte, length int) []byte {
	var out []byte
	var counter uint32
	for len(out) < length {
		buf := make([]byte, len(seed)+4)
		copy(buf, seed)
		binary.BigEndian.PutUint32(buf[len(seed):], counter)
		sum := sha1.Sum(buf)
		out = append(out, sum[:]...)
		counter++
	}
	return out[:length]
}

// DeriveSRPKeys derives the 16-byte request and response AES-128-CTR keys from the SRP session key.
func DeriveSRPKeys(sessionKey []byte) (requestKey []byte, responseKey []byte) {
	req := pbkdf2.Key(sessionKey, srpRequestSalt, 5, 16, sha1.New)
	resp := pbkdf2.Key(sessionKey, srpResponseSalt, 7, 16, sha1.New)
	return req, resp
}

// ComputeSRPClientProof performs the SRP-6a client proof computation matching AppleSRP.
func ComputeSRPClientProof(username, password string, modulusBytes, generatorBytes, saltBytes, serverPublicBytes []byte) (publicKey, clientProof, sessionKey []byte, err error) {
	n := new(big.Int).SetBytes(modulusBytes)
	g := new(big.Int).SetBytes(generatorBytes)
	bPub := new(big.Int).SetBytes(serverPublicBytes)
	if n.Sign() <= 0 || g.Sign() <= 0 || bPub.Sign() <= 0 || bPub.Cmp(n) >= 0 {
		return nil, nil, nil, errors.New("invalid SRP challenge parameters")
	}

	nLen := (n.BitLen() + 7) / 8
	nBytes := n.Bytes()
	gPadded := padBytes(g.Bytes(), nLen)
	bPadded := padBytes(bPub.Bytes(), nLen)

	idHash := sha1.Sum([]byte(username + ":" + password))
	xHash := sha1.Sum(append(append([]byte{}, saltBytes...), idHash[:]...))
	x := new(big.Int).SetBytes(xHash[:])
	verifier := new(big.Int).Exp(g, x, n)

	randBuf := make([]byte, nLen)
	if _, err := rand.Read(randBuf); err != nil {
		return nil, nil, nil, fmt.Errorf("failed to generate SRP nonce: %w", err)
	}
	a := new(big.Int).Add(new(big.Int).SetBytes(randBuf), big.NewInt(int64(n.BitLen())))
	aPub := new(big.Int).Exp(g, a, n)
	if aPub.Sign() == 0 {
		return nil, nil, nil, errors.New("degenerate SRP client public key")
	}
	aBytes := aPub.Bytes()
	aPadded := padBytes(aBytes, nLen)

	kSum := sha1.Sum(append(append([]byte{}, nBytes...), gPadded...))
	uSum := sha1.Sum(append(append([]byte{}, aPadded...), bPadded...))
	k := new(big.Int).SetBytes(kSum[:])
	u := new(big.Int).SetBytes(uSum[:])
	if k.Sign() == 0 || u.Sign() == 0 {
		return nil, nil, nil, errors.New("invalid SRP scrambling parameter")
	}

	kv := new(big.Int).Mod(new(big.Int).Mul(k, verifier), n)
	base := new(big.Int).Sub(bPub, kv)
	if base.Sign() < 0 {
		base.Add(base, n)
	}
	exp := new(big.Int).Add(a, new(big.Int).Mul(u, x))
	shared := new(big.Int).Exp(base, exp, n)
	sessionKey = MGF1SHA1(shared.Bytes(), 40)

	hN := sha1.Sum(modulusBytes)
	hG := sha1.Sum(generatorBytes)
	hU := sha1.Sum([]byte(username))
	var proofInput []byte
	for i := 0; i < len(hN); i++ {
		proofInput = append(proofInput, hN[i]^hG[i])
	}
	proofInput = append(proofInput, hU[:]...)
	proofInput = append(proofInput, saltBytes...)
	proofInput = append(proofInput, aBytes...)
	proofInput = append(proofInput, bPadded...)
	proofInput = append(proofInput, sessionKey...)
	proof := sha1.Sum(proofInput)

	return padBytes(aBytes, len(modulusBytes)), proof[:], sessionKey, nil
}

// StreamCipher is a stateful AES-128-CTR cipher matching AirPort 7.x encrypted ACP framing.
type StreamCipher struct {
	key     []byte
	counter [16]byte
	block   [16]byte
	offset  int
}

// NewStreamCipher constructs an AES-128-CTR stream cipher.
func NewStreamCipher(key, iv []byte) (*StreamCipher, error) {
	if len(key) != 16 || len(iv) != 16 {
		return nil, errors.New("AES-128-CTR requires 16-byte key and 16-byte IV")
	}
	sc := &StreamCipher{key: append([]byte(nil), key...)}
	copy(sc.counter[:], iv)
	return sc, nil
}

// Crypt encrypts or decrypts input in place of the running keystream.
func (s *StreamCipher) Crypt(input []byte) ([]byte, error) {
	blk, err := aes.NewCipher(s.key)
	if err != nil {
		return nil, err
	}
	out := make([]byte, len(input))
	for i, b := range input {
		if s.offset%16 == 0 {
			blk.Encrypt(s.block[:], s.counter[:])
			for j := 15; j >= 0; j-- {
				s.counter[j]++
				if s.counter[j] != 0 {
					break
				}
			}
			s.offset = 0
		}
		out[i] = b ^ s.block[s.offset]
		s.offset++
	}
	return out, nil
}

func padBytes(in []byte, length int) []byte {
	if len(in) >= length {
		return in[len(in)-length:]
	}
	out := make([]byte, length)
	copy(out[length-len(in):], in)
	return out
}
