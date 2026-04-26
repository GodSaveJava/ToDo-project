package llm

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strings"
	"time"
)

// DashScope OpenAI compatible base url (CN Beijing).
const dashscopeChatCompletionsURL = "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"

type dashscopeClient struct {
	apiKey string
	http   *http.Client
}

func NewDashscopeClient(apiKey string) Client {
	return &dashscopeClient{
		apiKey: strings.TrimSpace(apiKey),
		http: &http.Client{
			Timeout: 20 * time.Second,
		},
	}
}

type dashscopeReq struct {
	Model       string    `json:"model"`
	Messages    []Message `json:"messages"`
	Temperature float64   `json:"temperature,omitempty"`
	MaxTokens   int       `json:"max_tokens,omitempty"`
	Stream      bool      `json:"stream"`
}

type dashscopeResp struct {
	Choices []struct {
		Message struct {
			Content string `json:"content"`
		} `json:"message"`
	} `json:"choices"`
	Error *struct {
		Message string `json:"message"`
		Code    string `json:"code"`
	} `json:"error,omitempty"`
}

func (c *dashscopeClient) Chat(ctx context.Context, model string, messages []Message, temperature float64) (string, error) {
	if c.apiKey == "" {
		return "", errors.New("missing dashscope api key")
	}
	m := strings.TrimSpace(model)
	if m == "" {
		m = "qwen-plus-character"
	}

	body := dashscopeReq{
		Model:       m,
		Messages:    messages,
		Temperature: temperature,
		MaxTokens:   768,
		Stream:      false,
	}
	b, err := json.Marshal(body)
	if err != nil {
		return "", err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, dashscopeChatCompletionsURL, bytes.NewReader(b))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+c.apiKey)

	resp, err := c.http.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	// Limit error body to avoid memory blow-up.
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 2*1024*1024))
	if err != nil {
		return "", err
	}

	var out dashscopeResp
	if err := json.Unmarshal(raw, &out); err != nil {
		if resp.StatusCode >= 400 {
			return "", errors.New("llm upstream error")
		}
		return "", err
	}
	if out.Error != nil && strings.TrimSpace(out.Error.Message) != "" {
		return "", errors.New("llm upstream error: " + strings.TrimSpace(out.Error.Message))
	}
	if resp.StatusCode >= 400 {
		return "", errors.New("llm upstream error")
	}
	if len(out.Choices) == 0 {
		return "", errors.New("empty llm response")
	}
	text := strings.TrimSpace(out.Choices[0].Message.Content)
	if text == "" {
		return "", errors.New("empty llm response")
	}
	return text, nil
}

var _ Client = (*dashscopeClient)(nil)

