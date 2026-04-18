package asr

import (
	"encoding/binary"
)

// wavToPCM 尝试从 WAV 容器中提取 data chunk（PCM 裸数据）。
//
// 说明：
// - 仅做最小解析：扫描 RIFF/WAVE + chunk 列表，找到 "data" 后返回其 payload。
// - 解析失败时返回 (nil, false)。
func wavToPCM(wav []byte) ([]byte, bool) {
	if len(wav) < 12 {
		return nil, false
	}
	if string(wav[0:4]) != "RIFF" || string(wav[8:12]) != "WAVE" {
		return nil, false
	}

	// 从 12 字节开始遍历 chunk：| id(4) | size(4 LE) | payload(size) |
	i := 12
	for {
		if i+8 > len(wav) {
			return nil, false
		}
		chunkID := string(wav[i : i+4])
		chunkSize := int(binary.LittleEndian.Uint32(wav[i+4 : i+8]))
		i += 8
		if chunkSize < 0 || i+chunkSize > len(wav) {
			return nil, false
		}

		if chunkID == "data" {
			return wav[i : i+chunkSize], true
		}

		i += chunkSize
		// chunkSize 为奇数时会有 1 字节 padding
		if chunkSize%2 == 1 {
			i++
		}
		if i >= len(wav) {
			return nil, false
		}
	}
}
