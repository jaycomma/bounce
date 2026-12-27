package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/url"
	"regexp"
	"strconv"
	"strings"
)

type proxy struct {
	Tag    string `json:"tag"`
	Type   string `json:"type"` // http or socks
	Server string `json:"server"`
	Port   int    `json:"port"`
	User   string `json:"user,omitempty"`
	Pass   string `json:"pass,omitempty"`
	TLS    bool   `json:"tls,omitempty"`
}

type group struct {
	ID      string  `json:"id"`
	Name    string  `json:"name"`
	URL     string  `json:"url,omitempty"` // added from a link
	Proxies []proxy `json:"proxies"`
}

var hostRe = regexp.MustCompile(`^[A-Za-z0-9.-]+$`)

// parseProxies accepts a sing-box JSON file, or a plain list with one proxy per
// line: host:port, host:port:user:pass, user:pass@host:port, or a http/socks5 URL.
func parseProxies(data string) ([]proxy, error) {
	data = strings.TrimSpace(strings.TrimPrefix(data, "\ufeff"))
	var out []proxy
	if strings.HasPrefix(data, "{") {
		var c struct {
			Outbounds []struct {
				Type, Tag, Server, Username, Password string
				ServerPort                            int             `json:"server_port"`
				TLS                                   json.RawMessage `json:"tls"`
			} `json:"outbounds"`
		}
		if err := json.Unmarshal([]byte(data), &c); err != nil {
			return nil, errors.New("not a valid sing-box JSON file")
		}
		for _, o := range c.Outbounds {
			if o.Type == "http" || o.Type == "socks" {
				out = append(out, proxy{o.Tag, o.Type, o.Server, o.ServerPort, o.Username, o.Password, strings.Contains(string(o.TLS), "true")})
			}
		}
	} else {
		for n, l := range strings.Split(data, "\n") {
			l = strings.TrimSpace(l)
			if l == "" || strings.HasPrefix(l, "#") {
				continue
			}
			p, ok := parseLine(l)
			if !ok {
				return nil, fmt.Errorf("line %d is not a proxy I can read", n+1)
			}
			out = append(out, p)
		}
	}
	if len(out) == 0 {
		return nil, errors.New("no HTTP or SOCKS5 proxies found")
	}
	seen := map[string]bool{}
	for i := range out {
		p := &out[i]
		if !hostRe.MatchString(p.Server) || p.Port < 1 || p.Port > 65535 {
			return nil, fmt.Errorf("proxy %d has a bad server or port", i+1)
		}
		if p.Tag == "" || p.Tag == "PROXY" {
			p.Tag = fmt.Sprintf("Proxy %04d", i+1)
		}
		for seen[p.Tag] {
			p.Tag += "+"
		}
		seen[p.Tag] = true
	}
	return out, nil
}

func parseLine(l string) (proxy, bool) {
	p := proxy{Type: "http"}
	if i := strings.Index(l, "://"); i > 0 {
		u, err := url.Parse(l)
		if err != nil {
			return p, false
		}
		switch u.Scheme {
		case "socks", "socks5", "socks5h":
			p.Type = "socks"
		case "https":
			p.TLS = true
		case "http":
		default:
			return p, false
		}
		p.Server = u.Hostname()
		p.Port, _ = strconv.Atoi(u.Port())
		p.User = u.User.Username()
		p.Pass, _ = u.User.Password()
		return p, p.Port > 0
	}
	if at := strings.LastIndex(l, "@"); at > 0 {
		cred, addr := l[:at], l[at+1:]
		h, port, ok := strings.Cut(addr, ":")
		p.Server = h
		p.Port, _ = strconv.Atoi(port)
		p.User, p.Pass, _ = strings.Cut(cred, ":")
		return p, ok && p.Port > 0
	}
	f := strings.SplitN(l, ":", 4)
	if len(f) != 2 && len(f) != 4 {
		return p, false
	}
	p.Server = f[0]
	p.Port, _ = strconv.Atoi(f[1])
	if len(f) == 4 {
		p.User, p.Pass = f[2], f[3]
	}
	return p, p.Port > 0
}
