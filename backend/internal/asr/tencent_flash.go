package asr

import (
	"context"
	"fmt"
	"strings"

	"chatflow-backend/internal/config"

	speechasr "github.com/tencentcloud/tencentcloud-speech-sdk-go/asr"
	"github.com/tencentcloud/tencentcloud-speech-sdk-go/common"
)

type TencentFlashService struct {
	appID string
	cred  *common.Credential
}

func NewTencentFlashService(cfg config.Config) *TencentFlashService {
	return &TencentFlashService{
		appID: cfg.TencentAsrAppID,
		cred:  common.NewCredential(cfg.TencentSecretID, cfg.TencentSecretKey),
	}
}

func (s *TencentFlashService) Transcribe(ctx context.Context, req TranscribeRequest) (TranscribeResult, error) {
	_ = ctx
	if err := ValidateRequest(req); err != nil {
		return TranscribeResult{}, err
	}

	engine := NormalizeEngineType(req.EngineType)
	format, err := NormalizeFormat(req.Format)
	if err != nil {
		return TranscribeResult{}, err
	}

	recognizer := speechasr.NewFlashRecognizer(s.appID, s.cred)

	r := new(speechasr.FlashRecognitionRequest)
	r.EngineType = engine
	r.VoiceFormat = format
	r.SpeakerDiarization = 0
	r.FilterDirty = 0
	r.FilterModal = 0
	r.FilterPunc = 0
	r.ConvertNumMode = 1
	r.FirstChannelOnly = 1
	r.WordInfo = 0

	resp, err := recognizer.Recognize(r, req.Audio)
	if err != nil {
		return TranscribeResult{}, err
	}

	var text string
	if len(resp.FlashResult) > 0 {
		text = strings.TrimSpace(resp.FlashResult[0].Text)
	}
	if text == "" {
		return TranscribeResult{}, fmt.Errorf("empty transcription result")
	}

	return TranscribeResult{
		Text:      text,
		RequestID: resp.RequestId,
	}, nil
}
