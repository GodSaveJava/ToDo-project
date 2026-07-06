package auth

import "testing"

func TestParseBearerTokenStrict(t *testing.T) {
	tests := []struct {
		name   string
		header string
		want   string
		ok     bool
	}{
		{name: "valid", header: "Bearer abc.def.ghi", want: "abc.def.ghi", ok: true},
		{name: "missing", header: "", ok: false},
		{name: "bare token", header: "abc.def.ghi", ok: false},
		{name: "no space", header: "Bearerabc.def.ghi", ok: false},
		{name: "empty token", header: "Bearer ", ok: false},
		{name: "extra leading token space", header: "Bearer  abc.def.ghi", ok: false},
		{name: "extra trailing token space", header: "Bearer abc.def.ghi ", ok: false},
		{name: "lowercase scheme", header: "bearer abc.def.ghi", ok: false},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, ok := ParseBearerToken(tt.header)
			if ok != tt.ok || got != tt.want {
				t.Fatalf("ParseBearerToken(%q) = (%q, %v), want (%q, %v)", tt.header, got, ok, tt.want, tt.ok)
			}
		})
	}
}
