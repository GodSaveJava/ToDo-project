package llm

import (
	"context"
	"errors"
	"strings"

	"chatflow-backend/internal/config"
)

type Service struct {
	cfg    config.Config
	client Client
}

type Client interface {
	Chat(ctx context.Context, model string, messages []Message, temperature float64) (string, error)
}

func NewService(cfg config.Config) *Service {
	switch strings.ToLower(strings.TrimSpace(cfg.LlmMode)) {
	case "bailian":
		return &Service{
			cfg:    cfg,
			client: NewDashscopeClient(cfg.DashscopeAPIKey),
		}
	default:
		return &Service{
			cfg:    cfg,
			client: &mockClient{},
		}
	}
}

func (s *Service) Chat(ctx context.Context, req ChatRequest) (ChatResponse, error) {
	msgs, temp, err := validateRequest(req)
	if err != nil {
		return ChatResponse{}, err
	}
	model := strings.TrimSpace(s.cfg.LlmModel)
	if model == "" {
		model = "qwen-plus-character"
	}
	text, err := s.client.Chat(ctx, model, msgs, temp)
	if err != nil {
		return ChatResponse{}, err
	}
	return ChatResponse{Reply: strings.TrimSpace(text)}, nil
}

func validateRequest(req ChatRequest) ([]Message, float64, error) {
	if len(req.Messages) == 0 {
		return nil, 0, errors.New("messages cannot be empty")
	}
	if len(req.Messages) > 40 {
		return nil, 0, errors.New("too many messages, please shorten the conversation history")
	}
	totalChars := 0
	out := make([]Message, 0, len(req.Messages))
	for _, m := range req.Messages {
		role := strings.ToLower(strings.TrimSpace(m.Role))
		if role != "system" && role != "user" && role != "assistant" && role != "developer" {
			return nil, 0, errors.New("invalid message role")
		}
		content := strings.TrimSpace(m.Content)
		if content == "" {
			return nil, 0, errors.New("message content cannot be empty")
		}
		if len(content) > 8000 {
			return nil, 0, errors.New("message content is too long")
		}
		totalChars += len(content)
		if totalChars > 30000 {
			return nil, 0, errors.New("input content is too long")
		}
		out = append(out, Message{Role: role, Content: content})
	}
	temp := req.Temperature
	if temp == 0 {
		temp = 0.7
	}
	if temp < 0 || temp > 1.2 {
		return nil, 0, errors.New("temperature out of range")
	}
	return out, temp, nil
}

type mockClient struct{}

func (m *mockClient) Chat(ctx context.Context, model string, messages []Message, temperature float64) (string, error) {
	_ = ctx
	_ = model
	_ = temperature
	last := ""
	for i := len(messages) - 1; i >= 0; i-- {
		if messages[i].Role == "user" {
			last = strings.TrimSpace(messages[i].Content)
			break
		}
	}
	if last == "" {
		last = "I am here."
	}
	return "(mock) I heard you: " + last, nil
}

var _ Client = (*mockClient)(nil)
