package main

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
)

const (
	apiAddr  = "127.0.0.1:9191"
	tokenDir = "/var/mobile/Library/Bounce"
)

func token() string {
	os.MkdirAll(tokenDir, 0700)
	os.Chown(tokenDir, 501, 501)
	p := tokenDir + "/token"
	if b, err := os.ReadFile(p); err == nil && len(b) >= 32 {
		return strings.TrimSpace(string(b))
	}
	t := randHex(24)
	os.WriteFile(p, []byte(t), 0600)
	os.Chown(p, 501, 501)
	return t
}

func main() {
	cmd := "help"
	if len(os.Args) > 1 {
		cmd = os.Args[1]
	}
	if need := map[string]int{"import": 4, "use": 3, "select": 3}[cmd]; len(os.Args) < need {
		cmd = "help"
	}
	switch cmd {
	case "serve":
		go func() {
			serve() // returns only if it could not listen
			os.Exit(1)
		}()
		mainLoop()
	case "sniff":
		secs := 10
		if len(os.Args) > 2 {
			secs, _ = strconv.Atoi(os.Args[2])
		}
		e := newEngineReadOnly()
		a := e.allowSets()
		a.lookups = func() { // only the service knows which connections were its own lookups
			req, _ := http.NewRequest("GET", "http://"+apiAddr+"/lookups", nil)
			req.Header.Set("Authorization", "Bearer "+token())
			if r, err := (&http.Client{Timeout: 5 * time.Second}).Do(req); err == nil {
				m := map[string]time.Time{}
				json.NewDecoder(r.Body).Decode(&m)
				r.Body.Close()
				for k, t := range m {
					lookups.Store(k, t)
				}
			}
		}
		fl, notes := sniff(time.Duration(secs)*time.Second, a)
		b, _ := json.MarshalIndent(map[string]any{"flows": fl, "interfaces": notes}, "", " ")
		fmt.Println(string(b))
	case "sc":
		if len(os.Args) > 2 {
			fmt.Println(scGet(os.Args[2]))
		} else {
			fmt.Println(scList("(State|Setup):/Network/(Global|Service/.*|Interface/.*)/?.*"))
		}
	case "routes":
		rib, _ := syscall.RouteRIB(syscall.NET_RT_DUMP, 0)
		ms, _ := syscall.ParseRoutingMessage(rib)
		for _, m := range ms {
			r, ok := m.(*syscall.RouteMessage)
			if !ok {
				continue
			}
			sa, _ := syscall.ParseRoutingSockaddr(r)
			s := ""
			for _, a := range sa {
				if x, ok := a.(*syscall.SockaddrInet4); ok {
					s += fmt.Sprint(x.Addr, " ")
				}
			}
			if s != "" {
				n := ""
				if i, err := net.InterfaceByIndex(int(r.Header.Index)); err == nil {
					n = i.Name
				}
				fmt.Printf("%-8s flags=%#x %s\n", n, r.Header.Flags, s)
			}
		}
	case "fastpath":
		if len(os.Args) > 2 {
			fmt.Println(setFastPath(os.Args[2] == "1"))
		}
		fmt.Println("fast path on:", fastPathOn())
	case "cyclewifi":
		fmt.Println(cycleWifi())
	case "wifi":
		if len(os.Args) > 2 {
			wifiSet(os.Args[2] == "1")
		}
		fmt.Println("wifi power:", wifiPower())
	case "blocks":
		fmt.Println(pfState())
	case "dnstest": // lookups that cannot use fake addresses go over DoH through the proxy
		r := &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, n, a string) (net.Conn, error) {
			return (&net.Dialer{Timeout: 5 * time.Second}).DialContext(ctx, "udp", tunDNS+":53")
		}}
		ctx, c := context.WithTimeout(context.Background(), 12*time.Second)
		defer c()
		mx, err := r.LookupMX(ctx, "gmail.com")
		fmt.Println("MX gmail.com:", len(mx), "records", err)
		tx, err := r.LookupTXT(ctx, "google.com")
		fmt.Println("TXT google.com:", len(tx), "records", err)
	case "pf-off": // rescue switch
		pfctl("", "-F", "rules")
		pfctl("", "-d")
	case "set":
		if len(os.Args) != 4 {
			fmt.Println("usage: set <key> <value>, see `settings` for the keys")
			os.Exit(1)
		}
		var v any
		if json.Unmarshal([]byte(os.Args[3]), &v) != nil {
			v = os.Args[3]
		}
		call("POST", "/settings", map[string]any{os.Args[2]: v})
	case "status", "on", "off", "next", "previous", "random", "fastest", "exitip", "leakcheck", "groups", "settings", "log", "report", "connections", "reset":
		cli(cmd)
	case "import":
		b, err := os.ReadFile(os.Args[3])
		if err != nil {
			fmt.Println(err)
			os.Exit(1)
		}
		kind := "http"
		if len(os.Args) > 4 && strings.HasPrefix(os.Args[4], "socks") {
			kind = "socks"
		}
		call("POST", "/groups", map[string]string{"name": os.Args[2], "data": string(b), "type": kind})
	case "select":
		call("POST", "/select", map[string]string{"tag": os.Args[2]})
	case "use":
		call("POST", "/group", map[string]string{"id": os.Args[2]})
	default:
		fmt.Println("bounce on|off|status|next|previous|random|fastest|exitip|leakcheck|groups|use <list id>|select <proxy>|import <name> <file> [socks5]|settings|set <key> <value>|reset|log|report|connections|sniff [secs]|pf-off")
	}
}

func newEngineReadOnly() *engine {
	e := &engine{groups: map[string]*group{}, delays: map[string]int{}}
	e.st.Set = defaults()
	b, _ := os.ReadFile(dataDir + "/state.json")
	json.Unmarshal(b, &e.st)
	fs, _ := filepath.Glob(dataDir + "/groups/*.json")
	for _, f := range fs {
		var g group
		b, _ := os.ReadFile(f)
		if json.Unmarshal(b, &g) == nil {
			e.groups[g.ID] = &g
		}
	}
	return e
}

// allowed is what may leave the phone, for the leak watcher.
type allowed struct {
	proxies map[string]bool
	ports   map[int]bool
	serve   map[int]bool // our own ports that devices on the Wi-Fi may use
	lan     bool         // direct access to the local network is switched on
	lookups func()       // fetches the list of our own hostname lookups, if they happen in another process
}

func (e *engine) allowSets() allowed {
	s := e.st.Set
	a := allowed{proxies: map[string]bool{}, ports: map[int]bool{}, serve: map[int]bool{}, lan: s.LAN}
	for p, on := range map[int]bool{22: s.SSH, s.APIPort: s.API, s.SharePort: s.Share} {
		if on {
			a.serve[p] = true
		}
	}
	if g := e.groups[e.st.Group]; g != nil {
		for _, p := range g.Proxies {
			a.proxies[p.Server] = true
			for _, ip := range e.st.Hosts[p.Server] {
				a.proxies[ip] = true
			}
			a.ports[p.Port] = true
		}
	}
	return a
}

func cli(cmd string) {
	switch cmd {
	case "status", "groups", "settings", "log", "report", "connections":
		call("GET", "/"+cmd, nil)
	case "on":
		call("POST", "/enable", nil)
	case "off":
		call("POST", "/disable", nil)
	default:
		call("POST", "/"+cmd, nil)
	}
}

func call(method, path string, body any) {
	b, _ := json.Marshal(body)
	req, _ := http.NewRequest(method, "http://"+apiAddr+path, strings.NewReader(string(b)))
	req.Header.Set("Authorization", "Bearer "+token())
	r, err := (&http.Client{Timeout: 90 * time.Second}).Do(req)
	if err != nil {
		fmt.Println("service not running:", err)
		os.Exit(1)
	}
	defer r.Body.Close()
	x, _ := io.ReadAll(r.Body)
	var l struct{ Activity, Engine, Text string }
	if path == "/log" && json.Unmarshal(x, &l) == nil {
		x = []byte(l.Activity + "\n" + l.Engine)
	}
	if path == "/report" && json.Unmarshal(x, &l) == nil {
		x = []byte(l.Text)
	}
	fmt.Println(strings.TrimSpace(string(x)))
	if r.StatusCode >= 400 {
		os.Exit(1)
	}
}
