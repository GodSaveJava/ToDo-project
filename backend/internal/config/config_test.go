package config

import "testing"

func TestValidateJWTSecretRejectsWeakDefaults(t *testing.T) {
	for _, secret := range []string{
		"",
		"short",
		"change_me",
		"default",
		"please-change-me",
	} {
		t.Run(secret, func(t *testing.T) {
			if err := ValidateJWTSecret(secret); err == nil {
				t.Fatalf("expected %q to be rejected", secret)
			}
		})
	}
}

func TestValidateJWTSecretAcceptsStrongSecret(t *testing.T) {
	if err := ValidateJWTSecret("0123456789abcdef0123456789abcdef"); err != nil {
		t.Fatalf("expected strong secret to pass, got %v", err)
	}
}
