package main

import (
	"context"
	"errors"
	"io"
	"log"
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

func relay(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path == "/clients" && r.Method == "GET" {
		w.Header().Set("Cache-Control", "no-store")
		if clients.Load() == 0 {
			w.WriteHeader(204)
		} else {
			w.WriteHeader(200)
		}
		return
	}
	id := r.URL.Query().Get("id")
	if r.URL.Path != "/live" || !valid.MatchString(id) || (r.Method != "GET" && r.Method != "HEAD") {
		http.NotFound(w, r)
		return
	}
	clients.Add(1)
	defer clients.Add(-1)
	forward(w, r, "http://"+engine+"/ace/getstream?id="+id, 12*time.Second, time.Second)
}

func forward(w http.ResponseWriter, r *http.Request, target string, idle, delay time.Duration) {
	started := false
	buf := make([]byte, 32768)
	for failures := 0; failures < 7; failures++ {
		if failures > 0 {
			select {
			case <-r.Context().Done():
				return
			case <-time.After(delay << min(failures-1, 3)):
			}
		}
		ctx, cancel := context.WithCancel(r.Context())
		req, _ := http.NewRequestWithContext(ctx, r.Method, target, nil)
		if s := r.Header.Get("Range"); s != "" {
			req.Header.Set("Range", s)
		}
		resp, err := client.Do(req)
		if err == nil && resp.StatusCode >= 200 && resp.StatusCode < 300 {
			finite := resp.ContentLength >= 0 || resp.StatusCode == 206 || r.Method == "HEAD"
			if !started {
				for _, k := range []string{"Content-Type", "Content-Length", "Content-Range", "Accept-Ranges"} {
					if val := resp.Header.Get(k); val != "" {
						w.Header().Set(k, val)
					}
				}
				w.Header().Set("Cache-Control", "no-store")
				w.WriteHeader(resp.StatusCode)
				started = true
			}
			if finite {
				io.CopyBuffer(w, resp.Body, buf)
				resp.Body.Close()
				cancel()
				return
			}
			// Never splice a partial MPEG-TS packet into the next connection.
			packet := 1
			if resp.Header.Get("Content-Type") == "video/mp2t" {
				packet = 188
			}
			pending := 0
			since := time.Now()
			for {
				timer := time.AfterFunc(idle, cancel)
				n, readErr := resp.Body.Read(buf[pending:])
				timer.Stop()
				pending += n
				n = pending - pending%packet
				if n > 0 {
					if _, e := w.Write(buf[:n]); e != nil {
						resp.Body.Close()
						cancel()
						return
					}
					pending = copy(buf, buf[n:pending])
					w.(http.Flusher).Flush()
					if time.Since(since) > 10*time.Second {
						failures = 0
					}
				}
				if readErr != nil {
					break
				}
			}
		}
		if resp != nil {
			resp.Body.Close()
		}
		cancel()
		if r.Context().Err() != nil {
			return
		}
		log.Print("live source interrupted")
	}
	if !started {
		http.Error(w, "stream unavailable", 503)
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
