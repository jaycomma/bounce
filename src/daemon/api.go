package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/signal"
	"path/filepath"
	"runtime/debug"
	"slices"
	"strings"
	"sync/atomic"
	"syscall"
	"time"
)

// serve is the root service. The app and the command line talk to it over
// 127.0.0.1:9191 with a token that only root and the mobile user can read.
func serve() {
	if err := raiseMemory(os.Getpid(), 200); err != nil {
		fmt.Fprintln(os.Stderr, err)
	}
	debug.SetGCPercent(50)
	if b, err := os.ReadFile("/var/db/timezone/localtime"); err == nil { // Go does not find the time zone on iOS
		if l, err := time.LoadLocationFromTZData("Local", b); err == nil {
			time.Local = l
		}
	}
	e := newEngine()
	tok := token()
	if boot := bootTime(); max(boot-e.st.BootTime, e.st.BootTime-boot) > 120 { // first run since the phone started
		e.st.BootTime = boot
		if e.st.Set.StartOn && len(e.groups) > 0 {
			e.st.Enabled = true
		}
		e.save()
	}
	if e.st.Enabled { // firewall first, before anything can talk
		go func() { e.enable() }()
	} else {
		dnsClear()
	}
	buttonsStart(e)
	go e.watch()
	go e.auto()
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM, syscall.SIGINT)
	go func() { // service restart: leave the firewall up when protection is on
		<-sig
		e.mu.Lock()
		e.stopChild()
		if !e.st.Enabled {
			e.pfDown()
		}
		os.Exit(0)
	}()

	mux := http.NewServeMux()
	reply := func(w http.ResponseWriter, v any, err error) {
		w.Header().Set("Content-Type", "application/json")
		if err != nil {
			w.WriteHeader(400)
			v = map[string]string{"error": strings.ReplaceAll(err.Error(), "\n", ". ")}
		}
		json.NewEncoder(w).Encode(v)
	}
	body := func(r *http.Request) map[string]string {
		m := map[string]string{}
		json.NewDecoder(io.LimitReader(r.Body, 16<<20)).Decode(&m)
		return m
	}
	status := e.statusFunc()
	act := func(path string, f func(r *http.Request) error) { // do something, answer with the new status
		mux.HandleFunc(path, func(w http.ResponseWriter, r *http.Request) { err := f(r); reply(w, status(), err) })
	}
	get := func(path string, f func(r *http.Request) (any, error)) {
		mux.HandleFunc(path, func(w http.ResponseWriter, r *http.Request) { v, err := f(r); reply(w, v, err) })
	}
	ok := map[string]bool{"ok": true}

	act("GET /status", func(*http.Request) error { return nil })
	act("POST /enable", func(*http.Request) error {
		if e.live.Load() == "protected" {
			return nil // already on, and restarting would cut connections
		}
		return e.enable()
	})
	act("POST /disable", func(*http.Request) error { e.disable(); return nil })
	act("POST /select", func(r *http.Request) error { return e.selectProxy(body(r)["tag"], "picked") })
	for _, m := range []string{"next", "previous", "random", "fastest"} {
		act("POST /"+m, func(*http.Request) error { return e.step(m, m+" button") })
	}

	// settings
	get("GET /settings", func(*http.Request) (any, error) {
		e.mu.Lock()
		defer e.mu.Unlock()
		return map[string]any{"settings": e.st.Set, "secret": e.st.Secret, "lan": lanAddr(), "button_devices": buttonDevices(), "core": e.coreVer}, nil
	})
	get("POST /settings", func(r *http.Request) (any, error) {
		raw, _ := io.ReadAll(io.LimitReader(r.Body, 1<<16))
		err := e.setSettings(raw)
		return ok, err
	})
	get("POST /reset", func(*http.Request) (any, error) {
		e.mu.Lock()
		return ok, e.applyLocked(e.st.Set, defaults(), false)
	})
	get("POST /secret", func(r *http.Request) (any, error) { err := e.setSecret(body(r)["secret"]); return ok, err })

	// lists
	get("GET /groups", func(*http.Request) (any, error) {
		e.mu.Lock()
		defer e.mu.Unlock()
		out := []map[string]any{}
		for _, g := range e.groups {
			out = append(out, map[string]any{"id": g.ID, "name": g.Name, "count": len(g.Proxies), "active": g.ID == e.st.Group, "link": g.URL != ""})
		}
		return out, nil
	})
	read := func(m map[string]string) ([]proxy, []int, error) { // {"data": text} or {"url": link}, and "type"
		if m["url"] != "" {
			d, err := e.fetch(m["url"])
			if err != nil {
				return nil, nil, err
			}
			m["data"] = d
		}
		return parseProxies(m["data"], m["type"])
	}
	get("POST /parse", func(r *http.Request) (any, error) { // what would be added
		ps, bad, err := read(body(r))
		if err != nil && len(bad) == 0 {
			return nil, err
		}
		socks := 0
		for _, p := range ps {
			if p.Type == "socks" {
				socks++
			}
		}
		return map[string]any{"count": len(ps), "socks": socks, "skipped": len(bad), "lines": append([]int{}, bad[:min(3, len(bad))]...)}, nil
	})
	get("POST /groups", func(r *http.Request) (any, error) {
		m := body(r)
		ps, bad, err := read(m)
		if err != nil {
			return nil, err
		}
		g := &group{ID: randHex(4), Name: strings.TrimSpace(m["name"]), URL: m["url"], Kind: m["type"], Proxies: ps}
		if g.Name == "" {
			g.Name = fmt.Sprintf("List of %d", len(ps))
		}
		if err := g.write(); err != nil {
			return nil, err
		}
		e.mu.Lock()
		defer e.mu.Unlock()
		e.groups[g.ID] = g
		if e.st.Group == "" {
			e.st.Group = g.ID
			e.save()
		}
		e.note("Added list %s (%d)", g.Name, len(ps))
		return map[string]any{"id": g.ID, "name": g.Name, "count": len(ps), "skipped": len(bad)}, nil
	})
	act("POST /group", func(r *http.Request) error {
		id := body(r)["id"]
		e.mu.Lock()
		if e.groups[id] == nil {
			e.mu.Unlock()
			return errors.New("no such list")
		}
		e.st.Group = id
		e.save()
		on := e.st.Enabled
		e.note("Using list %s", e.groups[id].Name)
		e.mu.Unlock()
		if on {
			return e.enable()
		}
		return nil
	})
	get("POST /groups/{id}", func(r *http.Request) (any, error) { // rename, or refresh from its link
		m := body(r)
		e.mu.Lock()
		g := e.groups[r.PathValue("id")]
		e.mu.Unlock()
		if g == nil {
			return nil, errors.New("no such list")
		}
		n := *g
		if x := strings.TrimSpace(m["name"]); x != "" {
			n.Name = x
		}
		if m["refresh"] != "" {
			if g.URL == "" {
				return nil, errors.New("this list was not added from a link")
			}
			d, err := e.fetch(g.URL)
			if err != nil {
				return nil, err
			}
			if n.Proxies, _, err = parseProxies(d, g.Kind); err != nil {
				return nil, err
			}
		}
		if err := n.write(); err != nil {
			return nil, err
		}
		e.mu.Lock()
		e.groups[n.ID] = &n
		again := m["refresh"] != "" && e.st.Enabled && e.st.Group == n.ID
		e.mu.Unlock()
		if again {
			return ok, e.enable()
		}
		return map[string]any{"count": len(n.Proxies)}, nil
	})
	get("DELETE /groups/{id}", func(r *http.Request) (any, error) {
		id := filepath.Base(r.PathValue("id"))
		e.mu.Lock()
		defer e.mu.Unlock()
		if e.groups[id] == nil {
			return nil, errors.New("no such list")
		}
		if id == e.st.Group && e.st.Enabled {
			return nil, errors.New("turn protection off or pick another list first")
		}
		os.Remove(dataDir + "/groups/" + id + ".json")
		delete(e.groups, id)
		delete(e.st.Favs, id)
		delete(e.st.Recent, id)
		delete(e.st.Selected, id)
		if id == e.st.Group {
			e.st.Group = ""
			for k := range e.groups {
				e.st.Group = k
			}
		}
		e.save()
		return ok, nil
	})

	// proxies of the list in use
	get("GET /proxies", func(*http.Request) (any, error) {
		e.mu.Lock()
		defer e.mu.Unlock()
		tags := []string{}
		g, now, err := e.current()
		if err != nil {
			return map[string]any{"tags": tags}, nil
		}
		for _, p := range g.Proxies {
			tags = append(tags, p.Tag)
		}
		e.logMu.Lock()
		defer e.logMu.Unlock()
		d := map[string]int{}
		for k, v := range e.delays {
			d[k] = v
		}
		rec := slices.Clone(e.st.Recent[g.ID])
		slices.Reverse(rec)
		return map[string]any{"name": g.Name, "now": now, "tags": tags, "favs": append([]string{}, e.st.Favs[g.ID]...), "recent": append([]string{}, rec...), "delays": d, "testing": e.testing.Load()}, nil
	})
	get("POST /fav", func(r *http.Request) (any, error) {
		m := body(r)
		e.mu.Lock()
		defer e.mu.Unlock()
		f := slices.DeleteFunc(slices.Clone(e.st.Favs[e.st.Group]), func(t string) bool { return t == m["tag"] })
		if m["on"] == "1" {
			f = append(f, m["tag"])
		}
		e.st.Favs[e.st.Group] = f
		e.save()
		return ok, nil
	})
	get("POST /test", func(r *http.Request) (any, error) { // {"tags": [...]} runs in the background, results appear in /proxies
		var v struct{ Tags []string }
		json.NewDecoder(io.LimitReader(r.Body, 4<<20)).Decode(&v)
		e.testGen.Add(1)
		if e.live.Load() != "protected" && len(v.Tags) > 0 {
			return nil, errors.New("turn protection on first")
		}
		if len(v.Tags) > 0 {
			e.testing.Add(1)
			go func() { defer e.testing.Add(-1); e.testMany(v.Tags, 16) }()
		}
		return ok, nil
	})
	get("POST /exitip", func(*http.Request) (any, error) {
		ip, city, err := e.lookIP()
		return map[string]string{"ip": ip, "city": city}, err
	})

	get("POST /realip", func(*http.Request) (any, error) {
		ip, city, err := e.realIP()
		return map[string]string{"ip": ip, "city": city}, err
	})
	get("GET /lookups", func(*http.Request) (any, error) {
		m := map[string]any{}
		lookups.Range(func(k, t any) bool { m[k.(string)] = t; return true })
		return m, nil
	})
	get("GET /report", func(*http.Request) (any, error) { return map[string]string{"text": e.report()}, nil })

	// what is going on
	get("GET /connections", func(*http.Request) (any, error) { return e.connections() })
	get("DELETE /connections", func(r *http.Request) (any, error) {
		p := "/connections"
		if id := r.URL.Query().Get("id"); id != "" {
			p += "/" + url.PathEscape(id)
		}
		_, _, err := e.clash("DELETE", p, nil)
		return ok, err
	})
	get("GET /log", func(*http.Request) (any, error) {
		e.logMu.Lock()
		defer e.logMu.Unlock()
		return map[string]any{"activity": strings.Join(e.log, "\n"), "engine": engineLog()}, nil
	})
	get("DELETE /log", func(*http.Request) (any, error) {
		e.logMu.Lock()
		defer e.logMu.Unlock()
		e.log = nil
		os.Truncate(dataDir+"/core.log", 0)
		return ok, nil
	})
	get("POST /leakcheck", func(*http.Request) (any, error) {
		const secs = 12
		e.mu.Lock()
		a := e.allowSets()
		e.mu.Unlock()
		fl, notes := sniff(secs*time.Second, a)
		leaks := 0
		for _, f := range fl {
			if f.Kind == "LEAK" {
				leaks += f.Count
			}
		}
		e.note("Leak check: %d leaked packets", leaks)
		return map[string]any{"seconds": secs, "leaked_packets": leaks, "flows": fl, "interfaces": notes, "firewall": pfOK()}, nil
	})
	h := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer "+tok || r.Header.Get("Origin") != "" {
			http.Error(w, `{"error":"not allowed"}`, 403)
			return
		}
		mux.ServeHTTP(w, r)
	})
	fmt.Println(http.ListenAndServe(apiAddr, h))
}

func (e *engine) statusFunc() func() map[string]any {
	var last atomic.Pointer[map[string]any]
	return func() map[string]any {
		if !e.mu.TryLock() { // busy turning on: answer from the last snapshot
			m := map[string]any{}
			if p := last.Load(); p != nil {
				for k, v := range *p {
					m[k] = v
				}
			}
			m["phase"] = e.live.Load()
			return m
		}
		defer e.mu.Unlock()
		e.syncSelected()
		m := map[string]any{"enabled": e.st.Enabled, "phase": e.phase, "error": e.errMsg, "warning": e.warn, "exit_ip": e.exitIP, "city": e.city,
			"group": e.st.Group, "group_name": "", "proxy": "", "count": 0, "uptime": 0, "lan": lanAddr(), "local": cmpOr(lanAddr(), primaryAddr()), "show_ip": e.st.Set.ShowIP, "fav": false}
		if g, sel, err := e.current(); err == nil {
			m["group_name"], m["proxy"], m["count"] = g.Name, sel, len(g.Proxies)
			m["fav"] = slices.Contains(e.st.Favs[g.ID], sel)
		}
		if e.phase == "protected" {
			m["uptime"] = int(time.Since(e.since).Seconds())
		}
		last.Store(&m)
		return m
	}
}

// lookIP asks an IP lookup site, through the proxy, what address it sees.
func (e *engine) lookIP() (string, string, error) {
	if e.live.Load() != "protected" {
		return "", "", errors.New("protection is not on")
	}
	e.mu.Lock()
	show := e.st.Set.ShowIP
	e.mu.Unlock()
	if !show {
		return "", "", errors.New("exit IP lookup is turned off in Settings")
	}
	ip, city, err := probeIP(context.Background(), e.probeTransport())
	if err != nil {
		return "", "", errors.New("this proxy did not answer")
	}
	e.mu.Lock()
	e.exitIP, e.city = ip, city
	e.mu.Unlock()
	return ip, city, nil
}

// realIP asks the same site directly. Only while protection is off: turning it
// on cancels a request that is still running.
func (e *engine) realIP() (string, string, error) {
	e.mu.Lock()
	if e.phase != "off" || e.st.Enabled || !e.st.Set.ShowIP {
		e.mu.Unlock()
		return "", "", errors.New("only available while protection is off")
	}
	ctx, cancel := context.WithCancel(context.Background())
	e.direct = append(e.direct, cancel)
	e.mu.Unlock()
	defer cancel()
	ip, city, err := probeIP(ctx, &http.Transport{TLSClientConfig: tlsConf(), DisableKeepAlives: true})
	if err != nil {
		return "", "", errors.New("could not find out the address")
	}
	return ip, city, nil
}

func cmpOr(a, b string) string {
	if a != "" {
		return a
	}
	return b
}

func (e *engine) connections() (any, error) {
	type out struct {
		ID    string `json:"id"`
		Host  string `json:"host"`
		Up    int64  `json:"up"`
		Down  int64  `json:"down"`
		App   string `json:"app"`
		Path  string `json:"path"` // its bundle, for the icon
		Start string `json:"start"`
	}
	res := map[string]any{"up": 0, "down": 0, "list": []out{}}
	if e.live.Load() != "protected" {
		return res, nil
	}
	b, code, err := e.clash("GET", "/connections", nil)
	var v struct {
		DownloadTotal, UploadTotal, Memory int64
		Connections                        []struct {
			ID               string
			Metadata         struct{ Host, DestinationIP, DestinationPort, ProcessPath, Type string }
			Upload, Download int64
			Start            string
		}
	}
	if err != nil || code != 200 || json.Unmarshal(b, &v) != nil {
		return nil, errors.New("the proxy engine did not answer")
	}
	l := []out{}
	for _, c := range v.Connections {
		h := c.Metadata.Host
		if h == "" {
			h = c.Metadata.DestinationIP
		}
		l = append(l, out{c.ID, h + ":" + c.Metadata.DestinationPort, c.Upload, c.Download, appName(c.Metadata.ProcessPath, c.Metadata.Type), bundle(c.Metadata.ProcessPath), c.Start})
	}
	slices.SortFunc(l, func(a, b out) int { return strings.Compare(b.Start, a.Start) })
	return map[string]any{"up": v.UploadTotal, "down": v.DownloadTotal, "memory": v.Memory, "list": l}, nil
}

// appName makes a program path readable: "/.../Reddit.app/Reddit (mobile)" is Reddit.
func appName(path, typ string) string {
	if strings.HasSuffix(typ, "/share") {
		return "Shared proxy"
	}
	path, _, _ = strings.Cut(path, " (")
	if strings.Contains(path, "com.apple.WebKit") {
		return "Safari and web views"
	}
	if _, r, ok := strings.Cut(path, ".app/"); ok && strings.Contains(r, ".appex") {
		path = strings.TrimSuffix(path, r)
	}
	path = strings.TrimSuffix(filepath.Base(path), ".app")
	return strings.Trim(path, "./")
}

func bundle(path string) string {
	if i := strings.Index(path, ".app/"); i > 0 {
		return path[:i+4]
	}
	return ""
}

// fetch downloads a proxy list. While protection is on it goes through the proxy.
func (e *engine) fetch(u string) (string, error) {
	p, err := url.Parse(strings.TrimSpace(u))
	if err != nil || p.Host == "" || (p.Scheme != "https" && p.Scheme != "http") {
		return "", errors.New("the link must start with https:// or http://")
	}
	tr := &http.Transport{TLSClientConfig: tlsConf(), DisableKeepAlives: true}
	if e.live.Load() == "protected" {
		tr = e.probeTransport()
	}
	r, err := (&http.Client{Timeout: 25 * time.Second, Transport: tr}).Get(p.String())
	if err != nil {
		return "", errors.New("could not open the link")
	}
	defer r.Body.Close()
	if r.StatusCode != 200 {
		return "", fmt.Errorf("the link answered with an error (%s)", r.Status)
	}
	b, err := io.ReadAll(io.LimitReader(r.Body, 16<<20))
	return string(b), err
}

func (g *group) write() error {
	b, _ := json.Marshal(g)
	return writeAtomic(dataDir+"/groups/"+g.ID+".json", b, 0600)
}

func tail(path string, n int64) string {
	f, err := os.Open(path)
	if err != nil {
		return ""
	}
	defer f.Close()
	if s, err := f.Stat(); err == nil && s.Size() > n {
		f.Seek(-n, io.SeekEnd)
	}
	b, _ := io.ReadAll(io.LimitReader(f, n))
	return ansiRe.ReplaceAllString(string(b), "")
}

// engineLog leaves out the harmless lines every cut connection produces.
func engineLog() string {
	var out []string
	for _, l := range strings.Split(tail(dataDir+"/core.log", 60000), "\n") {
		if strings.Contains(l, "load closed: ") && (strings.Contains(l, "connection abort") || strings.Contains(l, "not connected") || strings.Contains(l, "reset by peer")) {
			continue
		}
		out = append(out, l)
	}
	return strings.Join(out, "\n")
}

func ifaceAddr(name string) string {
	if i, err := net.InterfaceByName(name); err == nil {
		as, _ := i.Addrs()
		for _, a := range as {
			if n, ok := a.(*net.IPNet); ok && n.IP.To4() != nil {
				return n.IP.String()
			}
		}
	}
	return ""
}
func lanAddr() string     { return ifaceAddr("en0") }
func primaryAddr() string { return ifaceAddr(primaryIface()) }
