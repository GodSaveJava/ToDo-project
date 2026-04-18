package asr

import (
	"context"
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

	audio := req.Audio
	// 兼容：如果客户端传的是 wav（带 header），尽量提取 data chunk 后以 pcm 发送，提升识别稳定性。
	if format == "wav" {
		if pcm, ok := wavToPCM(audio); ok && len(pcm) > 0 {
			audio = pcm
			format = "pcm"
		}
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

	resp, err := recognizer.Recognize(r, audio)
	if err != nil {
		return TranscribeResult{}, err
	}

	var parts []string
	for _, ch := range resp.FlashResult {
		if ch == nil {
			continue
		}
		if t := strings.TrimSpace(ch.Text); t != "" {
			parts = append(parts, t)
			continue
		}
		for _, s := range ch.SentenceList {
			if s == nil {
				continue
			}
			if t := strings.TrimSpace(s.Text); t != "" {
				parts = append(parts, t)
			}
		}
	}
	text := strings.TrimSpace(strings.Join(parts, ""))

	return TranscribeResult{
		Text:      text,
		RequestID: resp.RequestId,
	}, nil
}
