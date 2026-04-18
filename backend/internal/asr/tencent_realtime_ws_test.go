package asr

import "testing"

func TestSignaturePlaintext_SortsKeysAndFormats(t *testing.T) {
	host := "asr.cloud.tencent.com"
	path := "/asr/v2/1259220000"
	params := map[string]string{
		"voice_id":          "RnKu9FODFHK5FPps",
		"timestamp":         "1592294092",
		"engine_model_type": "16k_zh",
		"expired":           "1592380492",
		"secretid":          "AKIDEXAMPLE",
		"nonce":             "1592294092123",
		"voice_format":      "1",
		"needvad":           "1",
		"filter_punc":       "1",
	}

	got := signaturePlaintext(host, path, params)
	want := "asr.cloud.tencent.com/asr/v2/1259220000?" +
		"engine_model_type=16k_zh&" +
		"expired=1592380492&" +
		"filter_punc=1&" +
		"needvad=1&" +
		"nonce=1592294092123&" +
		"secretid=AKIDEXAMPLE&" +
		"timestamp=1592294092&" +
		"voice_format=1&" +
		"voice_id=RnKu9FODFHK5FPps"

	if got != want {
		t.Fatalf("signaturePlaintext mismatch\nwant: %s\ngot:  %s", want, got)
	}
}

func TestHmacSha1Base64_KnownVector(t *testing.T) {
	plain := "The quick brown fox jumps over the lazy dog"
	secret := "key"
	got := hmacSha1Base64(plain, secret)
	want := "3nybhbi3iqa8ino29wqQcBydtNk="
	if got != want {
		t.Fatalf("hmacSha1Base64 mismatch want=%q got=%q", want, got)
	}
}

