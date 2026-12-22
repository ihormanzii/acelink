package main

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"sync/atomic"
	"time"
)

// The engine redirects /ace/getstream through /ace/r/<hash>/<session>.
// Read that same session's stats without opening another playback connection.
var playbackPath = regexp.MustCompile(`^/ace/r/([a-fA-F0-9]{40}/[a-fA-F0-9]{32})$`)

type session struct{ path string }

var activeSession atomic.Pointer[session]

func trackPlayback(req *http.Request) func() {
	for req != nil {
		if match := playbackPath.FindStringSubmatch(req.URL.Path); match != nil {
			current := &session{path: "/ace/stat/" + match[1]}
			activeSession.Store(current)
			return func() { activeSession.CompareAndSwap(current, nil) }
		}
		if req.Response == nil {
			break
		}
		req = req.Response.Request
	}
	return func() {}
}

type playbackStats struct {
	Download *float64 `json:"speed_down,omitempty"`
	Upload   *float64 `json:"speed_up,omitempty"`
	Peers    *int     `json:"peers,omitempty"`
}

func readStats(ctx context.Context, endpoint string) playbackStats {
	ctx, cancel := context.WithTimeout(ctx, 1500*time.Millisecond)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return playbackStats{}
	}
	resp, err := client.Do(req)
	if err != nil {
		return playbackStats{}
	}
	defer resp.Body.Close()
	var body struct {
		Response playbackStats `json:"response"`
	}
	if resp.StatusCode != http.StatusOK || json.NewDecoder(io.LimitReader(resp.Body, 65536)).Decode(&body) != nil {
		return playbackStats{}
	}
	return body.Response
}

func memoryBytes() int64 {
	data, err := os.ReadFile("/sys/fs/cgroup/memory.current")
	if err != nil {
		return 0
	}
	total, _ := strconv.ParseInt(strings.TrimSpace(string(data)), 10, 64)
	// Match Docker's Linux working set by excluding inactive file cache.
	stat, _ := os.ReadFile("/sys/fs/cgroup/memory.stat")
	for _, line := range strings.Split(string(stat), "\n") {
		var cached int64
		if _, err := fmt.Sscanf(line, "inactive_file %d", &cached); err == nil && cached < total {
			return total - cached
		}
	}
	return total
}

func serveStats(w http.ResponseWriter, r *http.Request) {
	var snapshot struct {
		playbackStats
		Memory int64 `json:"memory_bytes,omitempty"`
	}
	if current := activeSession.Load(); current != nil {
		snapshot.playbackStats = readStats(r.Context(), "http://"+engine+current.path)
	}
	snapshot.Memory = memoryBytes()
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Cache-Control", "no-store")
	json.NewEncoder(w).Encode(snapshot)
}
