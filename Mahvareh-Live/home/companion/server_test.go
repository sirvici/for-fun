package main

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestMedia(t *testing.T) {
	data := "../checks/test-stream"
	h, e := openHome(t.TempDir())
	if e != nil {
		t.Fatal(e)
	}
	var server *httptest.Server
	server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/root.m3u8":
			io.WriteString(w, "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=2600000\nindex.m3u8\n")
		case "/live.m3u8":
			b, _ := os.ReadFile(filepath.Join(data, "index.m3u8"))
			io.WriteString(w, strings.ReplaceAll(string(b), "#EXT-X-ENDLIST", ""))
		case "/protected.m3u8":
			io.WriteString(w, "#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI=\"other\"\n#EXTINF:3,\nmedia.ts\n")
		default:
			http.FileServer(http.Dir(data)).ServeHTTP(w, r)
		}
	}))
	defer server.Close()
	// Local loopback fixtures replace the production outbound transport and source list.
	h.client = server.Client()
	h.allowed = func(u string) bool { return strings.HasPrefix(u, server.URL+"/") }
	api := httptest.NewServer(h)
	defer api.Close()
	call := func(req Input) Reply {
		b, _ := json.Marshal(req)
		res, err := http.Post(api.URL+"/remote", "application/json", bytes.NewReader(b))
		if err != nil {
			t.Fatal(err)
		}
		defer res.Body.Close()
		var reply Reply
		if err = json.NewDecoder(res.Body).Decode(&reply); err != nil {
			t.Fatal(err)
		}
		return reply
	}
	if call(Input{Action: "pair", Pin: "wrong"}).OK || call(Input{Action: "recordings"}).OK {
		t.Fatal("missing authentication")
	}
	k := call(Input{Action: "pair", Pin: h.pin}).Key
	if k == "" || k != h.key {
		t.Fatal("pair")
	}
	if call(Input{Action: "start", Key: k, URL: "http://localhost/bad"}).OK {
		t.Fatal("source allowlist")
	}
	if call(Input{Action: "start", Key: k, URL: server.URL + "/protected.m3u8", Name: "Access"}).OK {
		t.Fatal("should reject protected content")
	}
	for i, slug := range []string{"root.m3u8", "live.m3u8", "silent.mp3"} {
		inj := Input{Action: "start", Key: k, Name: strings.Split(slug, ".")[0], URL: server.URL + "/" + slug}
		if i == 2 {
			inj.Media = "radio"
		}
		started := call(inj)
		if !started.OK {
			t.Fatalf("start %v", started)
		}
		if i == 1 {
			time.Sleep(time.Millisecond * 80)
			if call(inj).OK {
				t.Fatal("concurrent capture")
			}
			if !call(Input{Action: "stop", Key: k}).OK {
				t.Fatal("stop")
			}
		}
		var list Reply
		for n := 0; n < 50; n++ {
			list = call(Input{Action: "recordings", Key: k})
			if list.Active == "" {
				break
			}
			time.Sleep(25 * time.Millisecond)
		}
		if len(list.Items) != i+1 {
			t.Fatalf("unexpected list %v", list)
		}
		for _, item := range list.Items {
			if !strings.Contains(item.Name, inj.Name) {
				continue
			}
			output, e := exec.Command("ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", api.URL+item.Path).CombinedOutput()
			if e != nil || len(output) == 0 {
				t.Fatalf("replay error %v %s", e, output)
			}
			t.Log(slug, "recorded and played, seconds", string(output))
		}
	}
	os.WriteFile(filepath.Join(h.base, "Movies", "Example.mp4"), []byte("hello-world"), 0600)
	os.Mkdir(filepath.Join(h.base, "Episodes", "Season 1"), 0700)
	os.WriteFile(filepath.Join(h.base, "Episodes", "Season 1", "S01E01.m4v"), []byte("hello-world"), 0600)
	for _, act := range []string{"movies", "episodes"} {
		items := call(Input{Action: act, Key: k}).Items
		if len(items) != 1 {
			t.Fatal("library indexing")
		}
		req, _ := http.NewRequest("GET", api.URL+items[0].Path, nil)
		req.Header.Set("Range", "bytes=0-4")
		res, e := http.DefaultClient.Do(req)
		if e != nil {
			t.Fatal(e)
		}
		b, _ := io.ReadAll(res.Body)
		res.Body.Close()
		if res.StatusCode != 206 || string(b) != "hello" {
			t.Fatal("Range support")
		}
	}
}
