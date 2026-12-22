package main

import (
	"bytes"
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

func TestReconnect(t *testing.T) {
	var attempts atomic.Int32
	packet := bytes.Repeat([]byte{71}, 188)
	source := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		n := attempts.Add(1)
		if n == 2 {
			http.Error(w, "offline", 503)
			return
		}
		w.Header().Set("Content-Type", "video/MP2T; profile=test")
		w.(http.Flusher).Flush()
		w.Write(packet)
		if n == 1 {
			w.Write([]byte{99})
			w.(http.Flusher).Flush()
			<-r.Context().Done()
		}
	}))
	defer source.Close()
	proxy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		forward(w, r, source.URL, 200*time.Millisecond, time.Millisecond)
	}))
	defer proxy.Close()
	c := http.Client{Timeout: 3 * time.Second}
	resp, err := c.Get(proxy.URL)
	if err != nil {
		t.Fatal(err)
	}
	defer resp.Body.Close()
	data := make([]byte, 376)
	if _, err := io.ReadFull(resp.Body, data); err != nil || !bytes.Equal(data, bytes.Repeat(packet, 2)) {
		t.Fatalf("stream recovery failed: %v", err)
	}
}

func TestFinite(t *testing.T) {
	var calls atomic.Int32
	source := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		io.WriteString(w, "file")
	}))
	defer source.Close()
	w := httptest.NewRecorder()
	forward(w, httptest.NewRequest("GET", "/", nil), source.URL, time.Second, time.Millisecond)
	if calls.Load() != 1 || w.Body.String() != "file" {
		t.Fatal("replayed a finite file")
	}
}

func TestRange(t *testing.T) {
	var calls atomic.Int32
	source := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		if r.Header.Get("Range") != "bytes=2-4" {
			t.Error("missing Range")
		}
		w.Header().Set("Content-Range", "bytes 2-4/6")
		w.WriteHeader(http.StatusPartialContent)
		w.(http.Flusher).Flush()
		io.WriteString(w, "cde")
	}))
	defer source.Close()
	req := httptest.NewRequest("GET", "/", nil)
	req.Header.Set("Range", "bytes=2-4")
	w := httptest.NewRecorder()
	forward(w, req, source.URL, time.Second, time.Millisecond)
	if calls.Load() != 1 || w.Code != 206 || w.Body.String() != "cde" || w.Header().Get("Content-Range") != "bytes 2-4/6" {
		t.Fatal("partial response was changed or replayed")
	}
}

func TestRetryLimit(t *testing.T) {
	var calls atomic.Int32
	source := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		w.WriteHeader(http.StatusBadGateway)
	}))
	defer source.Close()
	w := httptest.NewRecorder()
	forward(w, httptest.NewRequest("GET", "/", nil), source.URL, time.Second, time.Millisecond)
	if calls.Load() != 7 || w.Code != 503 {
		t.Fatalf("attempts=%d status=%d", calls.Load(), w.Code)
	}
}

func TestSessionTracking(t *testing.T) {
	url := "http://127.0.0.1:6878/ace/r/0123456789012345678901234567890123456789/01234567890123456789012345678901"
	first := trackPlayback(httptest.NewRequest("GET", url, nil))
	next := trackPlayback(httptest.NewRequest("GET", url, nil))
	first()
	if cur := activeSession.Load(); cur == nil || cur.path != "/ace/stat/0123456789012345678901234567890123456789/01234567890123456789012345678901" {
		t.Fatal("a stale disconnect cleared the current session")
	}
	next()
	if activeSession.Load() != nil {
		t.Fatal("session survived disconnect")
	}
}

func TestStats(t *testing.T) {
	source := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		io.WriteString(w, `{"response":{"peers":5,"speed_down":123.5,"speed_up":0,"token":"private"}}`)
	}))
	defer source.Close()
	stats := readStats(context.Background(), source.URL)
	if stats.Peers == nil || *stats.Peers != 5 || stats.Download == nil || *stats.Download != 123.5 || stats.Upload == nil || *stats.Upload != 0 {
		t.Fatal("incorrect statistics")
	}
}

// Echo the selected ID in place of an engine. No external stream is contacted.
type echoChannel struct{}

func (echoChannel) RoundTrip(r *http.Request) (*http.Response, error) {
	body := []byte(r.URL.Query().Get("id"))
	return &http.Response{StatusCode: 200, Header: make(http.Header), Body: io.NopCloser(bytes.NewReader(body)), ContentLength: int64(len(body))}, nil
}

func TestCurrentChannel(t *testing.T) {
	previous := client
	client = &http.Client{Transport: echoChannel{}}
	currentChannel.Store(nil)
	t.Cleanup(func() { client = previous; currentChannel.Store(nil) })

	check := func(method, path string, status int, want string) {
		t.Helper()
		w := httptest.NewRecorder()
		relay(w, httptest.NewRequest(method, path, nil))
		if w.Code != status || (want != "" && w.Body.String() != want) {
			t.Fatalf("%s %s: got %d %q", method, path, w.Code, w.Body.String())
		}
	}
	a := "0123456789012345678901234567890123456789"
	b := "abcdef0123456789012345678901234567890123"
	check("GET", "/live", 404, "")
	check("GET", "/live?id="+a, 200, a)
	check("HEAD", "/live?id="+b, 200, "")
	check("GET", "/live?id=bad", 404, "")
	check("GET", "/live", 200, a)
	check("GET", "/live?id="+b, 200, b)
	check("GET", "/live", 200, b)
}
