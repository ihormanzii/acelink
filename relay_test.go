package main

import (
	"bytes"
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
