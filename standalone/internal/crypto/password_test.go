package crypto

import "testing"

func TestHashAndVerifyPassword(t *testing.T) {
	hash, salt, err := HashPassword("CorrectHorse99")
	if err != nil {
		t.Fatalf("HashPassword failed: %v", err)
	}
	if hash == "" || salt == "" || hash == "CorrectHorse99" {
		t.Fatal("expected salted hex hash")
	}
	if !VerifyPassword("CorrectHorse99", hash, salt) {
		t.Fatal("expected valid password to verify")
	}
	if VerifyPassword("WrongPassword", hash, salt) {
		t.Fatal("expected wrong password to fail verification")
	}
}

func TestValidatePasswordPair(t *testing.T) {
	if err := ValidatePasswordPair("", ""); err == nil {
		t.Fatal("expected empty password error")
	}
	if err := ValidatePasswordPair("short", "short"); err == nil {
		t.Fatal("expected short password error")
	}
	if err := ValidatePasswordPair("longpassword1", "longpassword2"); err == nil {
		t.Fatal("expected mismatch error")
	}
	if err := ValidatePasswordPair("longpassword1", "longpassword1"); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}
