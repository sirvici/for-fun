package main

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const maxBytes = int64(4 << 30)
const chunkMax = int64(48 << 20)

var segmentFile = regexp.MustCompile(`^seg[0-9]{7}\.(ts|aac|m4s|mp3|mp4)$`)
var badChars = regexp.MustCompile(`[^a-zA-Z0-9._() -]+`)
var mapURI = regexp.MustCompile(`URI="([^"]+)"`)
var bitrate = regexp.MustCompile(`(?:^|[:,])BANDWIDTH=([0-9]+)`)

type Recording struct {
	name, dir, source string
	radio             bool
	cancel            context.CancelFunc
	done              chan struct{}
	ready             chan string
	size              int64
}

func (h *Home) begin(in Input) (bool, string) {
	u, e := url.Parse(in.URL)
	if e != nil || !checkTarget(u) || !h.allowed(in.URL) {
		return false, "Recording unavailable for this source"
	}
	if strings.HasSuffix(strings.ToLower(u.Path), ".mpd") {
		return false, "DASH recording is unavailable"
	}
	h.mu.Lock()
	if h.current != nil {
		h.mu.Unlock()
		return false, "Recording already in progress"
	}
	name := strings.TrimSpace(badChars.ReplaceAllString(in.Name, " "))
	if name == "" {
		name = "Broadcast"
	}
	if len(name) > 70 {
		name = name[:70]
	}
	folder := time.Now().Format("2006-01-02 15.04.05") + " - " + name
	if in.Media == "radio" {
		folder += "-Radio"
	}
	dir := filepath.Join(h.base, "Recordings", folder)
	if err := os.Mkdir(dir, 0700); err != nil {
		h.mu.Unlock()
		return false, "Cannot create recording folder"
	}
	ctx, cancel := context.WithTimeout(context.Background(), time.Hour)
	job := &Recording{name: name, dir: dir, source: in.URL, radio: in.Media == "radio", cancel: cancel, done: make(chan struct{}), ready: make(chan string, 1)}
	h.current = job
	h.last = "Starting recording"
	h.mu.Unlock()
	go func() {
		fmt.Println("   Recording requested  ", job.name)
		e := job.capture(ctx, h.client)
		cancel()
		msg := "Recording saved"
		if job.size == 0 {
			msg = "No media saved"
			os.Remove(dir)
		}
		if e != nil && !errors.Is(e, context.Canceled) && !errors.Is(e, context.DeadlineExceeded) {
			if job.size > 0 {
				msg = "Partial recording saved"
			} else {
				msg = "Stream cannot be recorded"
			}
			if errors.Is(e, unsupported) {
				msg = "Unsupported or protected feed"
			}
		}
		h.mu.Lock()
		h.current = nil
		h.last = msg
		h.mu.Unlock()
		fmt.Println("   "+msg+"   ", job.name)
		select {
		case job.ready <- msg:
		default:
		}
		close(job.done)
	}()
	select {
	case s := <-job.ready:
		if s != "" {
			return job.size > 0, s
		}
		return true, "Recording started"
	case <-time.After(5 * time.Second):
		return true, "Recorder connecting"
	}
}
func (h *Home) stop() (bool, string) {
	h.mu.Lock()
	rec := h.current
	h.mu.Unlock()
	if rec == nil {
		return false, "No active recording"
	}
	rec.cancel()
	select {
	case <-rec.done:
		h.mu.Lock()
		defer h.mu.Unlock()
		return true, h.last
	case <-time.After(6 * time.Second):
		return true, "Finishing recording"
	}
}

var unsupported = errors.New("unsupported source")

func fetch(ctx context.Context, c *http.Client, s string) (*http.Response, error) {
	req, e := http.NewRequestWithContext(ctx, "GET", s, nil)
	if e != nil || !checkTarget(req.URL) {
		return nil, unsupported
	}
	resp, e := c.Do(req)
	if e != nil {
		return nil, e
	}
	if resp.StatusCode != 200 {
		resp.Body.Close()
		return nil, errors.New("no public media")
	}
	return resp, nil
}
func join(base, child string) string {
	b, e := url.Parse(base)
	if e != nil {
		return ""
	}
	next, e := b.Parse(child)
	if e != nil || !checkTarget(next) {
		return ""
	}
	return next.String()
}

type chunk struct {
	seq           int
	src, init     string
	duration      float64
	discontinuity bool
}
type manifest struct {
	next     string
	segments []chunk
	complete bool
	target   float64
}

func parsePlaylist(base, body string) (manifest, error) {
	var p manifest
	if !strings.HasPrefix(strings.TrimSpace(body), "#EXTM3U") {
		return p, unsupported
	}
	pending := false
	bw, best, seq := 0, -1, 0
	var dur float64
	disc := false
	init := ""
	separate := strings.Contains(body, "#EXT-X-MEDIA:TYPE=AUDIO") && strings.Contains(body, "URI=")
	for _, raw := range strings.Split(body, "\n") {
		l := strings.TrimSpace(raw)
		switch {
		case strings.HasPrefix(l, "#EXT-X-KEY:") || strings.HasPrefix(l, "#EXT-X-SESSION-KEY:"):
			if l != "#EXT-X-KEY:METHOD=NONE" {
				return p, unsupported
			}
		case strings.HasPrefix(l, "#EXT-X-BYTERANGE"):
			return p, unsupported
		case strings.HasPrefix(l, "#EXT-X-MAP:"):
			match := mapURI.FindStringSubmatch(l)
			if len(match) < 2 || strings.Contains(l, "BYTERANGE=") {
				return p, unsupported
			}
			init = join(base, match[1])
		case strings.HasPrefix(l, "#EXT-X-TARGETDURATION:"):
			p.target, _ = strconv.ParseFloat(strings.TrimPrefix(l, "#EXT-X-TARGETDURATION:"), 64)
		case strings.HasPrefix(l, "#EXT-X-STREAM-INF:"):
			if separate && strings.Contains(l, "AUDIO=") {
				return p, unsupported
			}
			pending = true
			bw = 0
			match := bitrate.FindStringSubmatch(l)
			if len(match) > 1 {
				bw, _ = strconv.Atoi(match[1])
			}
		case strings.HasPrefix(l, "#EXT-X-MEDIA-SEQUENCE:"):
			seq, _ = strconv.Atoi(strings.TrimPrefix(l, "#EXT-X-MEDIA-SEQUENCE:"))
		case strings.HasPrefix(l, "#EXTINF:"):
			dur, _ = strconv.ParseFloat(strings.Split(strings.TrimPrefix(l, "#EXTINF:"), ",")[0], 64)
		case l == "#EXT-X-DISCONTINUITY":
			disc = true
		case l == "#EXT-X-ENDLIST":
			p.complete = true
		case l == "" || l[0] == '#':
		case pending:
			if best < 0 || (bw <= 7500000 && (bw > best || best > 7500000)) || (bw > 7500000 && bw < best) {
				p.next = join(base, l)
				best = bw
			}
			pending = false
		case dur > 0 && dur < 300:
			p.segments = append(p.segments, chunk{seq, join(base, l), init, dur, disc})
			seq++
			dur = 0
			disc = false
		}
	}
	if len(p.segments) == 0 && p.next == "" {
		return p, unsupported
	}
	return p, nil
}
func (r *Recording) capture(ctx context.Context, c *http.Client) error {
	src := r.source
	if r.radio && !strings.Contains(strings.ToLower(src), ".m3u8") {
		res, e := fetch(ctx, c, src)
		if e != nil {
			return e
		}
		defer res.Body.Close()
		mime := strings.ToLower(res.Header.Get("Content-Type"))
		if !strings.Contains(mime, "mpegurl") {
			ext := ".mp3"
			if strings.Contains(mime, "aac") || strings.Contains(strings.ToLower(src), ".aac") {
				ext = ".aac"
			}
			if !strings.HasPrefix(mime, "audio/") && !strings.HasPrefix(mime, "application/octet-stream") {
				return unsupported
			}
			file, err := os.OpenFile(filepath.Join(r.dir, "audio"+ext), os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
			if err != nil {
				return err
			}
			defer file.Close()
			b := make([]byte, 16384)
			for r.size < maxBytes {
				n, err := res.Body.Read(b)
				if n > 0 {
					if _, e := file.Write(b[:n]); e != nil {
						return e
					}
					if r.size == 0 {
						r.ready <- ""
					}
					r.size += int64(n)
				}
				if err == io.EOF {
					return nil
				}
				if err != nil {
					return err
				}
			}
			return nil
		}
		src = res.Request.URL.String()
		res.Body.Close()
	}
	list := []string{}
	target := 1
	high := -1
	lastInit := ""
	num := 0
	last := time.Now()
	// Finalize a playable VOD playlist on stop or if the network drops.
	defer func() {
		if len(list) > 0 {
			r.save(list, target)
		}
	}()
	for {
		if e := ctx.Err(); e != nil {
			return e
		}
		var data manifest
		for hop := 0; hop < 4; hop++ {
			sub, stop := context.WithTimeout(ctx, time.Second*18)
			res, e := fetch(sub, c, src)
			if e != nil {
				stop()
				return e
			}
			b, e := io.ReadAll(io.LimitReader(res.Body, 2<<20))
			res.Body.Close()
			stop()
			if e != nil {
				return e
			}
			base := res.Request.URL.String()
			data, e = parsePlaylist(base, string(b))
			if e != nil {
				return e
			}
			if data.next == "" {
				break
			}
			src = data.next
		}
		if len(data.segments) == 0 {
			return unsupported
		}
		segs := data.segments
		if high < 0 && !data.complete && len(segs) > 2 {
			segs = segs[len(segs)-2:]
		}
		for _, seg := range segs {
			if seg.seq <= high {
				continue
			}
			if r.size >= maxBytes {
				return nil
			}
			locals := []string{}
			if seg.discontinuity || high >= 0 && seg.seq > high+1 {
				locals = append(locals, "#EXT-X-DISCONTINUITY")
			}
			if seg.init != "" && lastInit != seg.init {
				num++
				name := fmt.Sprintf("seg%07d.mp4", num)
				if _, e := r.saveChunk(ctx, c, seg.init, name); e != nil {
					return e
				}
				locals = append(locals, "#EXT-X-MAP:URI=\""+name+"\"")
				lastInit = seg.init
			}
			ext := "ts"
			if seg.init != "" {
				ext = "m4s"
			} else if r.radio && strings.Contains(seg.src, ".aac") {
				ext = "aac"
			} else if r.radio && strings.Contains(seg.src, ".mp3") {
				ext = "mp3"
			}
			num++
			name := fmt.Sprintf("seg%07d.%s", num, ext)
			n, e := r.saveChunk(ctx, c, seg.src, name)
			if e != nil {
				return e
			}
			list = append(list, locals...)
			list = append(list, fmt.Sprintf("#EXTINF:%.5f,", seg.duration), name)
			target = max(target, int(math.Ceil(seg.duration)))
			first := high < 0
			high = seg.seq
			last = time.Now()
			r.size += n
			if first || num%6 == 0 {
				if e := r.save(list, target); e != nil {
					return e
				}
			}
			if first {
				r.ready <- ""
			}
		}
		if data.complete {
			return nil
		}
		if time.Since(last) > 80*time.Second {
			return errors.New("stalled")
		}
		pause := min(max(data.target/2, 1), 6)
		select {
		case <-time.After(time.Duration(pause*1000) * time.Millisecond):
		case <-ctx.Done():
			return ctx.Err()
		}
	}
}
func (r *Recording) saveChunk(ctx context.Context, c *http.Client, src, name string) (int64, error) {
	sub, stop := context.WithTimeout(ctx, 30*time.Second)
	defer stop()
	res, e := fetch(sub, c, src)
	if e != nil {
		return 0, e
	}
	defer res.Body.Close()
	tmp := filepath.Join(r.dir, ".part")
	f, e := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0600)
	if e != nil {
		return 0, e
	}
	n, e := io.Copy(f, io.LimitReader(res.Body, chunkMax+1))
	ce := f.Close()
	if e != nil || ce != nil || n == 0 || n > chunkMax || n+r.size > maxBytes {
		os.Remove(tmp)
		if ctx.Err() != nil {
			return 0, ctx.Err()
		}
		return 0, errors.New("incomplete segment")
	}
	return n, os.Rename(tmp, filepath.Join(r.dir, name))
}
func (r *Recording) save(list []string, target int) error {
	tmp := filepath.Join(r.dir, ".manifest")
	f, e := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0600)
	if e != nil {
		return e
	}
	w := bufio.NewWriter(f)
	fmt.Fprintf(w, "#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-PLAYLIST-TYPE:VOD\n#EXT-X-TARGETDURATION:%d\n#EXT-X-MEDIA-SEQUENCE:0\n", target)
	for _, line := range list {
		fmt.Fprintln(w, line)
	}
	fmt.Fprintln(w, "#EXT-X-ENDLIST")
	e = w.Flush()
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	return os.Rename(tmp, filepath.Join(r.dir, "index.m3u8"))
}
