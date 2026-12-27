package main

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	mrand "math/rand/v2"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

const (
	dataDir   = "/var/root/Library/Bounce"
	coreBin   = "/usr/local/libexec/bounce-core"
	webDir    = "/Applications/Bounce.app/web"
	tunAddr   = "172.19.0.1"
	tunDNS    = "172.19.0.2"
	probePort = 9192
)

type state struct {
	Enabled  bool                `json:"enabled"`
	Group    string              `json:"group"`
	Selected map[string]string   `json:"selected"`
	Secret   string              `json:"secret"`
	Probe    string              `json:"probe"`
	PFToken  string              `json:"pf_token"`
	Hosts    map[string][]string `json:"hosts"` // last known proxy server addresses
	DNSMode  string              `json:"dns_mode"`
	BootTime int64               `json:"boot_time"`
	Set      settings            `json:"settings"`
	Favs     map[string][]string `json:"favs"`
	Recent   map[string][]string `json:"recent"`
}

type engine struct {
	mu     sync.Mutex
	st     state
	groups map[string]*group
	phase  string // off, starting, protected, blocked
	errMsg string
	exitIP string
	child  *exec.Cmd
	gen    int
	since  time.Time
	stale  bool   // connections from before the firewall could see them may exist
	warn   string // result of the self-check after turning on
	city   string
	live   atomic.Value // phase, readable without the lock
	ips    []string
	pfSum  string // fingerprint of the rules we loaded and verified
	ports  []int

	direct   []context.CancelFunc // lookups of the real address that may still be running
	switched time.Time            // last switch, for the timed one
	stepping sync.Mutex
	coreVer  string
	testGen  atomic.Int64
	testing  atomic.Int64
	logMu    sync.Mutex // guards log and delays
	log      []string
	delays   map[string]int
}

var ansiRe = regexp.MustCompile("\x1b\\[[0-9;]*m")

func randHex(n int) string { b := make([]byte, n); rand.Read(b); return hex.EncodeToString(b) }

func newEngine() *engine {
	e := &engine{groups: map[string]*group{}, phase: "off", delays: map[string]int{}}
	e.st.Set = defaults()
	os.MkdirAll(dataDir+"/groups", 0700)
	os.Chmod(dataDir, 0700)
	if b, err := os.ReadFile(dataDir + "/state.json"); err == nil {
		json.Unmarshal(b, &e.st)
	}
	if e.st.Set.check() != nil {
		e.st.Set = defaults()
	}
	for _, m := range []*map[string][]string{&e.st.Favs, &e.st.Recent} {
		if *m == nil {
			*m = map[string][]string{}
		}
	}
	if e.st.Secret == "" {
		e.st.Secret = randHex(16)
	}
	if e.st.Probe == "" {
		e.st.Probe = randHex(12)
	}
	if e.st.Selected == nil {
		e.st.Selected = map[string]string{}
	}
	if e.st.Hosts == nil {
		e.st.Hosts = map[string][]string{}
	}
	fs, _ := filepath.Glob(dataDir + "/groups/*.json")
	for _, f := range fs {
		var g group
		if b, err := os.ReadFile(f); err == nil && json.Unmarshal(b, &g) == nil && len(g.Proxies) > 0 {
			e.groups[g.ID] = &g
		}
	}
	e.live.Store("off")
	e.stale = fastPathOn()
	if err := setFastPath(false); err != nil {
		fmt.Println(err)
	}
	if !e.st.Enabled { // when protection is on, the firewall from the last run must stay up
		pfctl("", "-F", "rules")
		pfReleaseStale(e.st.PFToken)
		e.st.PFToken = ""
	}
	e.save()
	return e
}

func writeAtomic(path string, b []byte, mode os.FileMode) error {
	t := path + ".tmp"
	if err := os.WriteFile(t, b, mode); err != nil {
		return err
	}
	return os.Rename(t, path)
}

func (e *engine) save() {
	b, _ := json.MarshalIndent(e.st, "", " ")
	writeAtomic(dataDir+"/state.json", b, 0600)
}

func (e *engine) current() (*group, string, error) {
	g := e.groups[e.st.Group]
	if g == nil {
		return nil, "", errors.New("add a proxy list first")
	}
	sel := e.st.Selected[g.ID]
	for _, p := range g.Proxies {
		if p.Tag == sel {
			return g, sel, nil
		}
	}
	return g, g.Proxies[0].Tag, nil
}

// physDialer binds to the physical interface so the lookup of the proxy
// server's own hostname does not loop through the tunnel.
func physDialer() *net.Dialer {
	return &net.Dialer{Timeout: 6 * time.Second, Control: func(_, _ string, c syscall.RawConn) error {
		var e error
		c.Control(func(fd uintptr) {
			if i, err := net.InterfaceByName(primaryIface()); err == nil {
				e = syscall.SetsockoptInt(int(fd), syscall.IPPROTO_IP, 25 /*IP_BOUND_IF*/, i.Index)
			}
		})
		return e
	}}
}

func primaryIface() string {
	for _, n := range []string{"en0", "en2", "en3", "pdp_ip0"} {
		i, err := net.InterfaceByName(n)
		if err != nil || i.Flags&net.FlagUp == 0 {
			continue
		}
		as, _ := i.Addrs()
		for _, a := range as {
			if x, ok := a.(*net.IPNet); ok && x.IP.To4() != nil && !x.IP.IsLinkLocalUnicast() {
				return n
			}
		}
	}
	return "en0"
}

// lookups remembers the local port of each hostname lookup, so the leak check can
// tell these connections from anything else that goes to the same server.
var lookups sync.Map // "server:local port" -> time

func ownLookup(dst string, sport int) bool {
	t, ok := lookups.Load(fmt.Sprintf("%s:%d", dst, sport))
	return ok && time.Since(t.(time.Time)) < 90*time.Second
}

// resolve looks up only the proxy company's hostname, over DNS-over-HTTPS, with
// the firewall opened to that one resolver for the length of the lookup.
func resolve(host, first string) ([]string, error) {
	if ip := net.ParseIP(host); ip != nil {
		return []string{host}, nil
	}
	var last error
	by := []struct{ ip, name string }{{"1.1.1.1", "cloudflare-dns.com"}, {"8.8.8.8", "dns.google"}}
	if first == "google" {
		by[0], by[1] = by[1], by[0]
	}
	for _, r := range by {
		pfctl("", "-t", "boot", "-T", "add", r.ip)
		d := physDialer()
		tr := &http.Transport{TLSClientConfig: tlsConf(), DisableKeepAlives: true, DialContext: func(ctx context.Context, n, _ string) (net.Conn, error) {
			for try := 0; ; try++ {
				port := 50000 + mrand.IntN(15000)
				d.LocalAddr = &net.TCPAddr{Port: port}
				lookups.Store(fmt.Sprintf("%s:%d", r.ip, port), time.Now())
				c, err := d.DialContext(ctx, "tcp4", r.ip+":443")
				if errors.Is(err, syscall.EADDRINUSE) && try < 5 {
					continue
				}
				return c, err
			}
		}}
		path := "/dns-query"
		if r.name == "dns.google" {
			path = "/resolve"
		}
		req, _ := http.NewRequest("GET", "https://"+r.name+path+"?type=A&name="+url.QueryEscape(host), nil)
		req.Header.Set("accept", "application/dns-json")
		c := http.Client{Transport: tr, Timeout: 9 * time.Second}
		resp, err := c.Do(req)
		var out []string
		if err == nil {
			var a struct {
				Answer []struct {
					Type int
					Data string
				}
			}
			err = json.NewDecoder(resp.Body).Decode(&a)
			resp.Body.Close()
			for _, x := range a.Answer {
				if x.Type == 1 && net.ParseIP(x.Data) != nil {
					out = append(out, x.Data)
				}
			}
		}
		pfctl("", "-t", "boot", "-T", "flush")
		if len(out) > 0 {
			sort.Strings(out)
			return out, nil
		}
		last = err
	}
	if last == nil {
		last = errors.New("no address found")
	}
	return nil, fmt.Errorf("could not look up the proxy server: %v", last)
}

func (e *engine) endpoints(g *group) (hosts []string, ports []int) {
	hs, ps := map[string]bool{}, map[int]bool{}
	for _, p := range g.Proxies {
		hs[p.Server] = true
		ps[p.Port] = true
	}
	for h := range hs {
		hosts = append(hosts, h)
	}
	for p := range ps {
		ports = append(ports, p)
	}
	sort.Strings(hosts)
	sort.Ints(ports)
	return
}

func (e *engine) buildConfig(g *group, sel string) ([]byte, error) {
	type m = map[string]any
	s := e.st.Set
	listen := "127.0.0.1"
	if s.API {
		listen = "0.0.0.0"
	}
	api := m{"external_controller": fmt.Sprintf("%s:%d", listen, s.APIPort), "secret": e.st.Secret, "access_control_allow_origin": []string{"http://127.0.0.1"}}
	if s.Dash {
		api["external_ui"] = webDir
	}
	if o := strings.Fields(s.Origins); len(o) > 0 {
		api["access_control_allow_origin"], api["access_control_allow_private_network"] = o, true
	}
	in := []any{
		m{"type": "tun", "tag": "tun", "interface_name": tunName, "address": []string{tunAddr + "/30"},
			"mtu": s.MTU, "stack": "gvisor", "auto_route": true,
			// explicit halves: on iOS the library would otherwise replace the real default route
			"route_address": []string{"1.0.0.0/8", "2.0.0.0/7", "4.0.0.0/6", "8.0.0.0/5", "16.0.0.0/4", "32.0.0.0/3", "64.0.0.0/2", "128.0.0.0/1"}},
		m{"type": "http", "tag": "probe", "listen": "127.0.0.1", "listen_port": probePort,
			"users": []any{m{"username": "probe", "password": e.st.Probe}}},
	}
	if s.Share {
		in = append(in, m{"type": "mixed", "tag": "share", "listen": "0.0.0.0", "listen_port": s.SharePort,
			"users": []any{m{"username": "bounce", "password": s.SharePass}}})
	}
	routes := []any{
		m{"port": 53, "action": "hijack-dns"},
		m{"network": "udp", "action": "reject"},
		m{"network": "icmp", "action": "reject"},
	}
	if b := strings.Fields(s.Blocked); len(b) > 0 {
		routes = append(routes, m{"domain_suffix": b, "action": "reject"})
	}
	rules := []any{m{"query_type": []string{"AAAA", "HTTPS", "SVCB"}, "action": "predefined", "rcode": "NOERROR"}}
	if s.FakeIP {
		rules = append(rules, m{"query_type": []string{"A"}, "server": "fake"})
	}
	var tags []string
	outs := []any{nil}
	predefined := m{}
	for _, p := range g.Proxies {
		o := m{"type": p.Type, "tag": p.Tag, "server": p.Server, "server_port": p.Port, "connect_timeout": fmt.Sprintf("%ds", s.ConnectS)}
		if p.Type == "socks" {
			o["version"] = "5"
		}
		if p.User != "" {
			o["username"], o["password"] = p.User, p.Pass
		}
		if p.TLS {
			o["tls"] = m{"enabled": true, "server_name": p.Server}
		}
		if net.ParseIP(p.Server) == nil {
			predefined[p.Server] = e.st.Hosts[p.Server]
			o["domain_resolver"] = "boot"
		}
		tags = append(tags, p.Tag)
		outs = append(outs, o)
	}
	outs[0] = m{"type": "selector", "tag": "PROXY", "outbounds": tags, "default": sel, "interrupt_exist_connections": s.CutConns}
	c := m{
		"log": m{"level": s.LogLevel, "timestamp": true, "output": dataDir + "/core.log"},
		"dns": m{
			"servers": []any{
				m{"type": "fakeip", "tag": "fake", "inet4_range": "198.18.0.0/15"},
				m{"type": "https", "tag": "remote", "server": s.dnsServer(), "detour": "PROXY"},
				m{"type": "hosts", "tag": "boot", "path": []string{"/dev/null"}, "predefined": predefined},
			},
			"rules":    rules,
			"final":    "remote",
			"strategy": "ipv4_only",
		},
		"inbounds":  in,
		"outbounds": outs, // note: no "direct" outbound exists at all
		"route": m{
			"rules": routes, "find_process": s.Apps,
			"final": "PROXY", "auto_detect_interface": true, "default_domain_resolver": "remote",
		},
		"certificate": m{"store": "mozilla"}, // the system store needs an iOS 15 function
		"experimental": m{
			"clash_api":  api,
			"cache_file": m{"enabled": true, "path": dataDir + "/cache.db", "cache_id": g.ID, "store_fakeip": true},
		},
	}
	return json.Marshal(c)
}

func (e *engine) clash(method, path string, body any) ([]byte, int, error) {
	return e.clashT(10*time.Second, method, path, body)
}

func (e *engine) clashT(limit time.Duration, method, path string, body any) ([]byte, int, error) {
	var r io.Reader
	if body != nil {
		b, _ := json.Marshal(body)
		r = bytes.NewReader(b)
	}
	req, _ := http.NewRequest(method, "http://"+e.clashAddr()+path, r)
	req.Header.Set("Authorization", "Bearer "+e.st.Secret)
	resp, err := (&http.Client{Timeout: limit, Transport: &http.Transport{DisableKeepAlives: true}}).Do(req)
	if err != nil {
		return nil, 0, err
	}
	defer resp.Body.Close()
	b, _ := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	return b, resp.StatusCode, nil
}

// up must be called with e.mu held. Order matters: firewall, then everything else.
func (e *engine) up(was bool) error {
	g, sel, err := e.current()
	if err != nil {
		return err
	}
	e.set("starting", "")
	for _, stop := range e.direct {
		stop()
	}
	e.direct = nil
	e.exitIP, e.city, e.warn = "", "", ""
	hosts, ports := e.endpoints(g)
	known := func() []string {
		var ips []string
		for _, h := range hosts {
			if net.ParseIP(h) != nil {
				ips = append(ips, h)
			} else {
				ips = append(ips, e.st.Hosts[h]...)
			}
		}
		return ips
	}
	e.ips, e.ports = known(), ports
	if err := setFastPath(false); err != nil {
		return err
	}
	if err := e.pfUp(e.ips, ports); err != nil {
		return err
	}
	if e.stale {
		if err := cycleWifi(); err != nil {
			return err
		}
		e.stale = false
	}
	for _, h := range hosts {
		if net.ParseIP(h) != nil {
			continue
		}
		a, err := resolve(h, e.st.Set.Boot)
		if err != nil {
			if len(e.st.Hosts[h]) > 0 {
				continue // use the last known addresses
			}
			return err
		}
		e.st.Hosts[h] = a
	}
	e.ips = known()
	if err := e.pfUp(e.ips, ports); err != nil {
		return err
	}
	cfg, err := e.buildConfig(g, sel)
	if err != nil {
		return err
	}
	if err := writeAtomic(dataDir+"/config.json", cfg, 0600); err != nil {
		return err
	}
	e.stopChild()
	os.Remove(dataDir + "/core.log")
	gen, err := 0, error(nil)
	for try := 0; try < 3; try++ {
		if gen, err = e.startCore(); err == nil {
			break
		}
		e.stopChild()
	}
	if err != nil {
		return err
	}
	if err := dnsSet(tunDNS, tunAddr, tunName, e.st.DNSMode == "primary"); err != nil {
		return err
	}
	e.st.Selected[g.ID] = sel
	e.save()
	e.since, e.switched = time.Now(), time.Now()
	if was {
		e.note("Engine restarted: %s, %s", g.Name, sel)
	} else {
		e.note("Protection on: %s, %s", g.Name, sel)
	}
	e.set("protected", "")
	go e.selfCheck(gen)
	return nil
}

func (e *engine) startCore() (int, error) {
	errf, _ := os.Create(dataDir + "/core.err")
	c := exec.Command(coreBin, "run", "-c", dataDir+"/config.json", "-D", dataDir)
	c.Env = append(os.Environ(), "_MSSafeMode=1", "_SubstituteSafeMode=1")
	c.Stdout, c.Stderr = errf, errf
	if err := c.Start(); err != nil {
		return 0, err
	}
	errf.Close()
	e.child = c
	if err := raiseMemory(c.Process.Pid, 400); err != nil {
		fmt.Fprintln(os.Stderr, err)
	}
	e.gen++
	gen := e.gen
	done := make(chan struct{})
	go func() { c.Wait(); close(done); e.childExited(gen) }()
	for end := time.Now().Add(7 * time.Second); time.Now().Before(end); {
		select {
		case <-done:
			b, _ := os.ReadFile(dataDir + "/core.err")
			return gen, fmt.Errorf("proxy core stopped: %s", lastLine(string(b)))
		case <-time.After(100 * time.Millisecond):
		}
		if b, code, err := e.clashT(time.Second, "GET", "/version", nil); err == nil && code == 200 {
			var v struct{ Version string }
			json.Unmarshal(b, &v)
			e.coreVer = v.Version
			return gen, nil
		}
	}
	return gen, errors.New("proxy core did not start")
}

func lastLine(s string) string {
	l := strings.Split(strings.TrimSpace(s), "\n")
	return l[len(l)-1]
}

func (e *engine) stopChild() {
	if e.child != nil && e.child.Process != nil {
		e.gen++
		p := e.child.Process
		p.Signal(syscall.SIGTERM)
		for i := 0; i < 30; i++ {
			if p.Signal(syscall.Signal(0)) != nil {
				break
			}
			time.Sleep(100 * time.Millisecond)
		}
		p.Kill()
		e.child = nil
	}
}

func (e *engine) childExited(gen int) {
	e.mu.Lock()
	defer e.mu.Unlock()
	if gen != e.gen {
		return
	}
	e.child = nil
	if e.st.Enabled {
		e.set("blocked", "proxy core stopped, traffic is blocked")
	}
}

func (e *engine) enable() error {
	e.mu.Lock()
	defer e.mu.Unlock()
	was := e.st.Enabled && e.phase == "protected"
	e.st.Enabled = true
	e.save()
	if err := e.up(was); err != nil {
		// fail closed: firewall stays up, nothing leaves the phone
		e.set("blocked", err.Error())
		if e.groups[e.st.Group] == nil {
			e.st.Enabled = false
			e.set("off", err.Error())
			e.save()
		}
		return err
	}
	return nil
}

func (e *engine) disable() {
	e.mu.Lock()
	defer e.mu.Unlock()
	e.st.Enabled = false
	e.save()
	e.live.Store("stopping")
	dnsClear()
	e.stopChild()
	e.pfDown()
	e.note("Protection off")
	e.set("off", "")
	e.exitIP, e.city, e.warn = "", "", ""
}

func (e *engine) selectProxy(tag, why string) error {
	e.mu.Lock()
	defer e.mu.Unlock()
	g, _, err := e.current()
	if err != nil {
		return err
	}
	found := false
	for _, p := range g.Proxies {
		found = found || p.Tag == tag
	}
	if !found {
		return errors.New("no such proxy")
	}
	if e.phase == "protected" {
		if _, code, err := e.clash("PUT", "/proxies/PROXY", map[string]string{"name": tag}); err != nil || code != 204 {
			return fmt.Errorf("switch failed (%d)", code)
		}
	}
	e.used(g.ID, tag, why)
	return nil
}

// used records a completed switch.
func (e *engine) used(id, tag, why string) {
	if e.st.Selected[id] == tag && len(e.st.Recent[id]) > 0 {
		return
	}
	e.st.Selected[id] = tag
	r := append(slices.DeleteFunc(slices.Clone(e.st.Recent[id]), func(t string) bool { return t == tag }), tag)
	e.st.Recent[id] = r[max(0, len(r)-30):]
	e.exitIP, e.city, e.switched = "", "", time.Now()
	e.save()
	e.note("Switched to %s (%s)", tag, why)
}

// syncSelected picks up switches made directly through the Clash API.
func (e *engine) syncSelected() {
	if e.phase != "protected" {
		return
	}
	b, code, err := e.clash("GET", "/proxies/PROXY", nil)
	var v struct{ Now string }
	if err != nil || code != 200 || json.Unmarshal(b, &v) != nil || v.Now == "" {
		return
	}
	if e.st.Selected[e.st.Group] != v.Now {
		e.used(e.st.Group, v.Now, "Clash API")
	}
}

// probeTransport reaches the internet through the current proxy, also for root.
func (e *engine) probeTransport() *http.Transport {
	pu, _ := url.Parse(fmt.Sprintf("http://probe:%s@127.0.0.1:%d", e.st.Probe, probePort))
	return &http.Transport{TLSClientConfig: tlsConf(), Proxy: http.ProxyURL(pu), DisableKeepAlives: true}
}

func probeIP(ctx context.Context, tr *http.Transport) (ip, city string, err error) {
	c := http.Client{Timeout: 9 * time.Second, Transport: tr}
	get := func(u string) (*http.Response, error) {
		r, _ := http.NewRequestWithContext(ctx, "GET", u, nil)
		return c.Do(r)
	}
	if r, er := get("http://ip-api.com/json/?fields=query,city,regionName,countryCode"); er == nil {
		var v struct{ Query, City, RegionName, CountryCode string }
		json.NewDecoder(io.LimitReader(r.Body, 4096)).Decode(&v)
		r.Body.Close()
		if net.ParseIP(v.Query) != nil {
			return v.Query, strings.Trim(v.City+", "+v.RegionName+" "+v.CountryCode, ", "), nil
		}
	}
	for _, u := range []string{"https://api.ipify.org", "https://checkip.amazonaws.com"} {
		r, er := get(u)
		if er != nil {
			err = er
			continue
		}
		b, _ := io.ReadAll(io.LimitReader(r.Body, 200))
		r.Body.Close()
		if ip = strings.TrimSpace(string(b)); net.ParseIP(ip) != nil {
			return ip, "", nil
		}
		err = fmt.Errorf("proxy answered %s", r.Status)
	}
	return "", "", err
}

// watch keeps the promises: firewall present, core alive, LAN range current.
func (e *engine) watch() {
	lan := strings.Join(lanNets(), " ")
	backoff := 0
	for n := 0; ; n++ {
		time.Sleep(2 * time.Second)
		e.mu.Lock()
		if fastPathOn() {
			e.stale = true
			setFastPath(false)
		}
		if e.st.Enabled {
			now := strings.Join(lanNets(), " ")
			if run, sum := pfState(); now != lan || !run || sum != e.pfSum {
				lan = now
				tok := e.st.PFToken
				if err := e.pfUp(e.ips, e.ports); err != nil {
					e.st.PFToken = ""
					pfReleaseStale(tok)
					if err = e.pfUp(e.ips, e.ports); err != nil {
						e.set("blocked", err.Error())
						e.stopChild()
					}
				}
			}
			switch e.phase {
			case "blocked":
				if backoff > 0 {
					backoff--
				} else if err := e.up(false); err != nil {
					e.set("blocked", err.Error())
					backoff = 10
				}
			case "protected":
				if e.scMissing() {
					dnsSet(tunDNS, tunAddr, tunName, e.st.DNSMode == "primary")
				}
				if s, err := os.Stat(dataDir + "/core.log"); err == nil && s.Size() > 4<<20 {
					os.Truncate(dataDir+"/core.log", 0)
				}
				if n%8 == 0 {
					e.syncSelected()
				}
			}
		}
		e.mu.Unlock()
	}
}

func (e *engine) scMissing() bool {
	return !strings.Contains(scGet("State:/Network/Service/com.bouncetweak.bounce/DNS"), tunDNS)
}
func (e *engine) set(phase, msg string) {
	e.phase, e.errMsg = phase, msg
	e.live.Store(phase)
}

// selfCheck watches the real interfaces right after turning on. If anything
// still goes out directly, it cuts all old connections once and looks again.
func (e *engine) selfCheck(gen int) {
	look := func() string {
		e.mu.Lock()
		a := e.allowSets()
		e.mu.Unlock()
		fl, _ := sniff(6*time.Second, a)
		for _, f := range fl {
			if f.Kind == "LEAK" {
				return fmt.Sprintf("%s %s:%d", f.Proto, f.Dst, f.Port)
			}
		}
		return ""
	}
	time.Sleep(time.Second)
	if look() == "" {
		return
	}
	e.mu.Lock()
	if gen != e.gen {
		e.mu.Unlock()
		return
	}
	cycleWifi()
	e.mu.Unlock()
	time.Sleep(time.Second)
	if l := look(); l != "" {
		e.mu.Lock()
		if gen == e.gen {
			e.warn = "An old connection is still open (" + l + "). Turn Airplane Mode on and off once."
		}
		e.mu.Unlock()
	}
}
