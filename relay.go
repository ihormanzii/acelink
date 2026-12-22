package main

import (
	"context"
	"errors"
	"io"
	"log"
	"mime"
	"net"
	"net/http"
	"os"
	"os/exec"
	"regexp"
	"sync/atomic"
	"time"
)

const engine = "127.0.0.1:6878"

var valid = regexp.MustCompile("^[0-9a-fA-F]{40}$")
var client = &http.Client{
	Transport: &http.Transport{DisableCompression: true, ResponseHeaderTimeout: 20 * time.Second,
		DialContext: (&net.Dialer{Timeout: 2 * time.Second}).DialContext},
	CheckRedirect: func(r *http.Request, via []*http.Request) error {
		if r.URL.Scheme != "http" || r.URL.Host != engine || len(via) > 6 {
			return errors.New("unexpected redirect")
		}
		return nil
	},
}

var clients atomic.Int64
var currentChannel atomic.Pointer[string]

func relay(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path == "/stats" && r.Method == http.MethodGet {
		serveStats(w, r)
		return
	}
	if r.URL.Path == "/clients" && r.Method == "GET" {
		w.Header().Set("Cache-Control", "no-store")
		if clients.Load() == 0 {
			w.WriteHeader(204)
		} else {
			w.WriteHeader(200)
		}
		return
	}
	if r.URL.Path != "/live" || (r.Method != http.MethodGet && r.Method != http.MethodHead) {
		http.NotFound(w, r)
		return
	}
	id := r.URL.Query().Get("id")
	if r.URL.RawQuery == "" {
		if current := currentChannel.Load(); current != nil {
			id = *current
		}
	}
	if !valid.MatchString(id) {
		http.NotFound(w, r)
		return
	}
	// A TV can reopen /live without needing to know the channel ID.
	if r.Method == http.MethodGet && r.URL.RawQuery != "" {
		currentChannel.Store(&id)
	}
	clients.Add(1)
	defer clients.Add(-1)
	forward(w, r, "http://"+engine+"/ace/getstream?id="+id, 12*time.Second, time.Second)
}

const maxRetries = 6

func forward(w http.ResponseWriter, r *http.Request, target string, idle, delay time.Duration) {
	req, err := http.NewRequestWithContext(r.Context(), r.Method, target, nil)
	if err != nil {
		http.Error(w, "invalid source", http.StatusBadGateway)
		return
	}
	if value := r.Header.Get("Range"); value != "" {
		req.Header.Set("Range", value)
	}

	stream := liveStream{writer: w, buf: make([]byte, 32*1024)}
	for attempt := 0; attempt <= maxRetries; attempt++ {
		if attempt > 0 {
			select {
			case <-r.Context().Done():
				return
			case <-time.After(delay << min(attempt-1, 3)):
			}
		}
		if !stream.transfer(req, idle) || r.Context().Err() != nil {
			return
		}
		if stream.stable {
			attempt = 0
		}
	}
	if !stream.started {
		http.Error(w, "stream unavailable", http.StatusServiceUnavailable)
	}
}

type liveStream struct {
	writer  http.ResponseWriter
	buf     []byte
	started bool
	stable  bool
}

// transfer owns one source connection. Only an interrupted live source should retry.
func (s *liveStream) transfer(req *http.Request, idle time.Duration) (retry bool) {
	s.stable = false
	ctx, cancel := context.WithCancel(req.Context())
	defer cancel()
	resp, err := client.Do(req.WithContext(ctx))
	if err != nil {
		return true
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return true
	}

	if !s.started {
		for _, key := range []string{"Content-Type", "Content-Length", "Content-Range", "Accept-Ranges"} {
			if value := resp.Header.Get(key); value != "" {
				s.writer.Header().Set(key, value)
			}
		}
		s.writer.Header().Set("Cache-Control", "no-store")
		s.writer.WriteHeader(resp.StatusCode)
		s.started = true
	}
	if resp.ContentLength >= 0 || resp.StatusCode == http.StatusPartialContent || req.Method == http.MethodHead {
		io.CopyBuffer(s.writer, resp.Body, s.buf)
		return false
	}
	defer trackPlayback(resp.Request)()
	return s.copyLive(resp, idle, cancel)
}

func (s *liveStream) copyLive(resp *http.Response, idle time.Duration, cancel context.CancelFunc) (retry bool) {
	// Keep incomplete MPEG-TS packets local to this connection.
	packet := 1
	if kind, _, _ := mime.ParseMediaType(resp.Header.Get("Content-Type")); kind == "video/mp2t" {
		packet = 188
	}
	pending := 0
	since := time.Now()
	controller := http.NewResponseController(s.writer)
	for {
		timer := time.AfterFunc(idle, cancel)
		n, err := resp.Body.Read(s.buf[pending:])
		timer.Stop()
		pending += n
		if ready := pending - pending%packet; ready > 0 {
			if _, writeErr := s.writer.Write(s.buf[:ready]); writeErr != nil {
				return false
			}
			if flushErr := controller.Flush(); flushErr != nil && !errors.Is(flushErr, http.ErrNotSupported) {
				return false
			}
			pending = copy(s.buf, s.buf[ready:pending])
			s.stable = time.Since(since) > 10*time.Second
		}
		if err != nil {
			return true
		}
	}
}

func main() {
	go func() {
		s := http.Server{Addr: ":6888", Handler: http.HandlerFunc(relay), ReadHeaderTimeout: 5 * time.Second, IdleTimeout: 30 * time.Second}
		log.Fatal(s.ListenAndServe())
	}()
	for i := 0; i < 5; i++ {
		start := time.Now()
		cmd := exec.Command("/acestream/python/bin/python", append([]string{"main.py", "@/opt/acestream/acestream.conf", "--disable-sentry", "--disable-upnp", "--log-stdout"}, os.Args[1:]...)...)
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		err := cmd.Run()
		if err == nil {
			return
		}
		log.Print("engine stopped: ", err)
		if time.Since(start) > time.Minute {
			i = 0
		}
		time.Sleep(time.Second << i)
	}
	os.Exit(1)
}
