// Mahvareh Home. Personal LAN media shelf and unencrypted broadcast recorder.
// No accounts, analytics, remote control service, or external dependencies.
package main

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	_ "embed"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

//go:embed sources.bin
var enabled []byte

const port = "9734"

type Item struct {
	Name string `json:"name"`
	Path string `json:"path"`
	Kind string `json:"kind"`
}
type Input struct {
	Action string `json:"action"`
	Pin    string `json:"pin"`
	Key    string `json:"key"`
	Name   string `json:"name"`
	URL    string `json:"url"`
	Media  string `json:"media"`
}
type Reply struct {
	OK      bool   `json:"ok"`
	Message string `json:"message"`
	Key     string `json:"key,omitempty"`
	Active  string `json:"active"`
	Items   []Item `json:"items"`
}
type Home struct {
	base, pin, key, ticket string
	mu                     sync.Mutex
	bad                    int
	cooldown               time.Time
	files                  map[string]string
	current                *Recording
	last                   string
	client                 *http.Client
	allowed                func(string) bool
}

func token() string {
	b := make([]byte, 24)
	if _, e := rand.Read(b); e != nil {
		panic(e)
	}
	return hex.EncodeToString(b)
}
func permitted(u string) bool {
	digest := sha256.Sum256([]byte(u))
	value := binary.BigEndian.Uint64(digest[:8])
	i := sort.Search(len(enabled)/8, func(i int) bool { return binary.BigEndian.Uint64(enabled[i*8:]) >= value })
	return i < len(enabled)/8 && binary.BigEndian.Uint64(enabled[i*8:]) == value
}
func local(ip net.IP) bool { return ip != nil && (ip.IsPrivate() || ip.IsLoopback()) }
func public(ip net.IP) bool {
	if ip == nil || !ip.IsGlobalUnicast() || local(ip) || ip.IsLinkLocalUnicast() {
		return false
	}
	if b := ip.To4(); b != nil {
		return b[0] != 0 && b[0] < 224 && !(b[0] == 100 && b[1] >= 64 && b[1] <= 127) && !(b[0] == 198 && (b[1] == 18 || b[1] == 19))
	}
	return ip[0]&0xe0 == 0x20
}
func checkTarget(u *url.URL) bool {
	if u == nil || u.User != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" {
		return false
	}
	p := u.Port()
	if p == "" || p == "80" || p == "443" {
		return true
	}
	n, e := strconv.Atoi(p)
	return e == nil && n >= 1024 && n <= 65535 && n != 9734
}
func remoteClient() *http.Client {
	tr := &http.Transport{TLSHandshakeTimeout: 9 * time.Second, ResponseHeaderTimeout: 14 * time.Second, IdleConnTimeout: 20 * time.Second, MaxIdleConns: 3}
	tr.DialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
		host, p, e := net.SplitHostPort(addr)
		if e != nil {
			return nil, e
		}
		addrs, e := net.DefaultResolver.LookupIPAddr(ctx, host)
		if e != nil {
			return nil, e
		}
		d := net.Dialer{Timeout: 9 * time.Second}
		for _, a := range addrs {
			if public(a.IP) {
				if c, e := d.DialContext(ctx, "tcp", net.JoinHostPort(a.IP.String(), p)); e == nil {
					return c, nil
				}
			}
		}
		return nil, errors.New("public broadcast address unreachable")
	}
	return &http.Client{Transport: tr, CheckRedirect: func(r *http.Request, prior []*http.Request) error {
		if len(prior) > 5 || !checkTarget(r.URL) {
			return errors.New("unsupported redirect")
		}
		return nil
	}}
}
func openHome(dir string) (*Home, error) {
	for _, d := range []string{"Movies", "Episodes", "Recordings"} {
		if e := os.MkdirAll(filepath.Join(dir, d), 0700); e != nil {
			return nil, e
		}
	}
	path := filepath.Join(dir, ".pairing-key")
	if st, e := os.Lstat(path); e == nil && !st.Mode().IsRegular() {
		return nil, errors.New("invalid pairing file")
	}
	b, err := os.ReadFile(path)
	if os.IsNotExist(err) {
		b = []byte(token())
		err = os.WriteFile(path, b, 0600)
	}
	if err != nil || len(b) != 48 {
		return nil, errors.New("cannot read the private pairing file")
	}
	pin, e := rand.Int(rand.Reader, big.NewInt(900000))
	if e != nil {
		return nil, e
	}
	h := &Home{base: dir, key: string(b), pin: fmt.Sprint(100000 + pin.Int64()), ticket: token(), client: remoteClient(), allowed: permitted, files: make(map[string]string)}
	return h, nil
}
func (h *Home) library(kind string) []Item {
	folder := map[string]string{"movies": "Movies", "episodes": "Episodes", "recordings": "Recordings"}[kind]
	rows := []Item{}
	if folder == "" {
		return rows
	}
	dir := filepath.Join(h.base, folder)
	h.mu.Lock()
	activeDir := ""
	if h.current != nil {
		activeDir = h.current.dir
	}
	h.mu.Unlock()
	newFiles := map[string]string{}
	filepath.WalkDir(dir, func(path string, d os.DirEntry, err error) error {
		if err != nil || d == nil {
			return nil
		}
		if d.Type()&os.ModeSymlink != 0 || strings.HasPrefix(d.Name(), ".") || path == activeDir {
			if d.IsDir() {
				return filepath.SkipDir
			}
			return nil
		}
		if d.IsDir() || !d.Type().IsRegular() {
			return nil
		}
		ext := strings.ToLower(filepath.Ext(path))
		video := ext == ".mp4" || ext == ".m4v" || ext == ".mkv" || ext == ".mov"
		audio := ext == ".mp3" || ext == ".aac" || ext == ".m4a"
		hls := d.Name() == "index.m3u8" && folder == "Recordings"
		if !video && !audio && !hls {
			return nil
		}
		rel, _ := filepath.Rel(dir, path)
		name := strings.TrimSuffix(rel, filepath.Ext(rel))
		if folder == "Recordings" && filepath.Dir(rel) != "." {
			name = filepath.Dir(rel)
		}
		if hls && strings.HasSuffix(name, "-Radio") {
			audio = true
		}
		typ := "film"
		if audio {
			typ = "sound"
		}
		id := fmt.Sprintf("%x", sha256.Sum256([]byte(folder+"/"+rel)))[:24]
		newFiles[id] = path
		p := "/media/" + h.ticket + "/" + id + "/file" + ext
		if hls {
			p = "/media/" + h.ticket + "/" + id + "/index.m3u8"
		}
		rows = append(rows, Item{strings.ReplaceAll(filepath.ToSlash(name), "/", " - "), p, typ})
		if len(rows) >= 5000 {
			return filepath.SkipAll
		}
		return nil
	})
	if folder == "Recordings" {
		sort.SliceStable(rows, func(i, j int) bool { return rows[i].Name > rows[j].Name })
	}
	h.mu.Lock()
	for id, p := range newFiles {
		h.files[id] = p
	}
	h.mu.Unlock()
	return rows
}
func same(a, b string) bool { return a != "" && subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1 }
func (h *Home) serveMedia(w http.ResponseWriter, r *http.Request) {
	parts := strings.Split(strings.TrimPrefix(r.URL.Path, "/media/"), "/")
	if len(parts) != 3 || !same(parts[0], h.ticket) {
		http.NotFound(w, r)
		return
	}
	h.mu.Lock()
	path := h.files[parts[1]]
	h.mu.Unlock()
	if path == "" {
		http.NotFound(w, r)
		return
	}
	leaf := parts[2]
	if filepath.Base(path) == "index.m3u8" {
		if leaf != "index.m3u8" && !segmentFile.MatchString(leaf) {
			http.NotFound(w, r)
			return
		}
		path = filepath.Join(filepath.Dir(path), leaf)
	} else if leaf != "file"+strings.ToLower(filepath.Ext(path)) {
		http.NotFound(w, r)
		return
	}
	actual, e := filepath.EvalSymlinks(path)
	if e != nil || filepath.Clean(actual) != filepath.Clean(path) {
		http.NotFound(w, r)
		return
	}
	types := map[string]string{".mp4": "video/mp4", ".m4v": "video/mp4", ".mkv": "video/x-matroska", ".m3u8": "application/vnd.apple.mpegurl", ".ts": "video/mp2t", ".m4s": "video/iso.segment", ".mp3": "audio/mpeg", ".aac": "audio/aac", ".m4a": "audio/mp4"}
	if mime := types[strings.ToLower(filepath.Ext(path))]; mime != "" {
		w.Header().Set("Content-Type", mime)
	}
	http.ServeFile(w, r, path)
}
func (h *Home) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	if !local(net.ParseIP(host)) || r.Header.Get("Origin") != "" {
		http.Error(w, "Local clients only", 403)
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	if (r.Method == "GET" || r.Method == "HEAD") && strings.HasPrefix(r.URL.Path, "/media/") {
		h.serveMedia(w, r)
		return
	}
	if r.Method != "POST" || r.URL.Path != "/remote" {
		http.NotFound(w, r)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	var in Input
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&in); err != nil {
		http.Error(w, "Invalid request", 400)
		return
	}
	out := Reply{Items: []Item{}}
	defer func() {
		h.mu.Lock()
		if h.current != nil {
			out.Active = h.current.name
		}
		h.mu.Unlock()
		json.NewEncoder(w).Encode(out)
	}()
	if in.Action == "pair" {
		h.mu.Lock()
		defer h.mu.Unlock()
		if time.Now().Before(h.cooldown) {
			out.Message = "Wait one minute before retrying"
			return
		}
		if !same(in.Pin, h.pin) {
			h.bad++
			if h.bad >= 5 {
				h.cooldown = time.Now().Add(time.Minute)
				h.bad = 0
			}
			out.Message = "Incorrect pairing code"
			return
		}
		h.bad = 0
		out.Key = h.key
		out.OK = true
		out.Message = "Computer paired"
		return
	}
	if !same(in.Key, h.key) {
		out.Message = "Pair your computer again"
		return
	}
	switch in.Action {
	case "movies", "episodes", "recordings":
		out.Items = h.library(in.Action)
		out.OK = true
		if in.Action == "recordings" {
			h.mu.Lock()
			out.Message = h.last
			h.mu.Unlock()
		}
	case "start":
		out.OK, out.Message = h.begin(in)
	case "stop":
		out.OK, out.Message = h.stop()
	default:
		out.Message = "Unknown action"
	}
}
func lan() []string {
	result := []string{}
	list, _ := net.InterfaceAddrs()
	for _, a := range list {
		network, ok := a.(*net.IPNet)
		if ok && network.IP.To4() != nil && network.IP.IsPrivate() {
			result = append(result, network.IP.String())
		}
	}
	return result
}
func main() {
	home, err := os.UserHomeDir()
	if err != nil {
		fmt.Println(err)
		return
	}
	folder := filepath.Join(home, "Mahvareh Media")
	h, err := openHome(folder)
	if err != nil {
		fmt.Println(err)
		return
	}
	fmt.Printf("\n   MAHVAREH HOME     |     Personal recorder\n\n   Your media folder   %s\n\n", folder)
	var bound bool
	for _, ip := range lan() {
		ln, e := net.Listen("tcp4", ip+":"+port)
		if e != nil {
			continue
		}
		bound = true
		fmt.Printf("   Roku pairing code   %s:%s\n", ip, h.pin)
		srv := &http.Server{Handler: h, ReadHeaderTimeout: 6 * time.Second, ReadTimeout: 15 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 8192}
		go srv.Serve(ln)
	}
	if !bound {
		fmt.Println("   No private IPv4 address available. Join your home network and close other instances.")
		time.Sleep(15 * time.Second)
		return
	}
	fmt.Println("\n   Open Recordings on Roku, select Pair computer and enter the full code.\n   Leave this window open while watching personal files or recording.\n   Use only on a trusted home network. Never forward this port.\n   Record only broadcasts you have permission to save.\n   Stop recording from the Roku before closing this window.\n\n   Press Enter to shut down.")
	var stop string
	fmt.Scanln(&stop)
	h.stop()
}
