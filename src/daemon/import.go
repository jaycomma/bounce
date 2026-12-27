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
	URL     string  `json:"url,omitempty"`  // added from a link
	Kind    string  `json:"kind,omitempty"` // type of its lines that don't name one
	Proxies []proxy `json:"proxies"`
}

var hostRe = regexp.MustCompile(`^[A-Za-z0-9.-]+$`)

// parseProxies accepts a sing-box JSON file, or a plain list with one proxy per
// line (see parseLine). kind is the type of lines that don't name one: http or
// socks. Lines it can't read are skipped, and their numbers are returned.
func parseProxies(data, kind string) (out []proxy, bad []int, err error) {
	if kind != "socks" {
		kind = "http"
	}
	data = strings.TrimSpace(strings.TrimPrefix(data, "\ufeff"))
	good := func(p proxy) bool { return hostRe.MatchString(p.Server) && p.Port > 0 && p.Port < 65536 }
	if strings.HasPrefix(data, "{") {
		var c struct {
			Outbounds []struct {
				Type, Tag, Server, Username, Password string
				ServerPort                            int             `json:"server_port"`
				TLS                                   json.RawMessage `json:"tls"`
			} `json:"outbounds"`
		}
		if err := json.Unmarshal([]byte(data), &c); err != nil {
			return nil, nil, errors.New("this is not a valid sing-box JSON file")
		}
		for i, o := range c.Outbounds {
			if o.Type != "http" && o.Type != "socks" {
				continue
			}
			p := proxy{o.Tag, o.Type, o.Server, o.ServerPort, o.Username, o.Password, strings.Contains(string(o.TLS), "true")}
			if !good(p) {
				bad = append(bad, i+1)
				continue
			}
			out = append(out, p)
		}
	} else {
		for n, l := range strings.Split(data, "\n") {
			l = strings.Trim(strings.TrimSpace(l), "\"',;")
			if l == "" || strings.HasPrefix(l, "#") || strings.HasPrefix(l, "//") {
				continue
			}
			p, ok := parseLine(l, kind)
			if !ok || !good(p) {
				bad = append(bad, n+1)
				continue
			}
			out = append(out, p)
		}
	}
	if len(out) == 0 {
		return nil, bad, errors.New("no HTTP or SOCKS5 proxies found. Check the format")
	}
	seen := map[string]bool{}
	for i := range out {
		p := &out[i]
		if p.Tag == "" || p.Tag == "PROXY" {
			p.Tag = fmt.Sprintf("Proxy %04d", i+1)
		}
		for seen[p.Tag] {
			p.Tag += "+"
		}
		seen[p.Tag] = true
	}
	return out, bad, nil
}

// address reads host:port.
func address(s string) (string, int, bool) {
	h, port, ok := strings.Cut(s, ":")
	n, err := strconv.Atoi(port)
	return h, n, ok && err == nil && n > 0 && n < 65536 && hostRe.MatchString(h)
}

// parseLine reads one proxy:
//
//	host:port                      host:port:user:pass
//	user:pass@host:port            user:pass:host:port
//	host:port@user:pass            host port user pass (also with commas)
//
// each optionally after http://, https:// or socks5://, and with #name at the
// end of such a link.
func parseLine(l, kind string) (proxy, bool) {
	p := proxy{Type: kind}
	if i := strings.Index(l, "://"); i > 0 {
		switch strings.ToLower(l[:i]) {
		case "socks", "socks5", "socks5h":
			p.Type = "socks"
		case "https":
			p.Type, p.TLS = "http", true
		case "http":
			p.Type = "http"
		default:
			return p, false
		}
		if u, err := url.Parse(l); err == nil && u.Port() != "" { // knows about %40 and the like
			p.Server, p.Tag = u.Hostname(), strings.TrimSpace(u.Fragment)
			p.Port, _ = strconv.Atoi(u.Port())
			p.User = u.User.Username()
			p.Pass, _ = u.User.Password()
			return p, true
		}
		l = l[i+3:]
		if h, name, ok := strings.Cut(l, "#"); ok {
			l, p.Tag = h, strings.TrimSpace(name)
		}
		l = strings.TrimSuffix(l, "/")
	}
	if !strings.Contains(l, ":") {
		l = strings.Join(strings.FieldsFunc(l, func(r rune) bool { return strings.ContainsRune(" \t,;|", r) }), ":")
	}
	var ok bool
	if at := strings.LastIndex(l, "@"); at > 0 {
		if p.Server, p.Port, ok = address(l[at+1:]); ok {
			p.User, p.Pass, _ = strings.Cut(l[:at], ":")
			return p, true
		}
		at = strings.Index(l, "@")
		if p.Server, p.Port, ok = address(l[:at]); ok {
			p.User, p.Pass, _ = strings.Cut(l[at+1:], ":")
			return p, true
		}
		return p, false
	}
	f := strings.SplitN(l, ":", 4)
	if len(f) != 2 && len(f) != 4 {
		return p, false
	}
	first := func() bool { p.Server, p.Port, ok = address(f[0] + ":" + f[1]); return ok }
	if len(f) == 2 {
		return p, first()
	}
	all := strings.Split(l, ":")
	n := len(all)
	host, port, last := address(all[n-2] + ":" + all[n-1])
	if first() && (strings.Contains(f[0], ".") || !last || !strings.Contains(host, ".")) {
		p.User, p.Pass = f[2], f[3]
		return p, true
	}
	if last { // user:pass:host:port, and the password may contain a colon
		p.Server, p.Port, p.User, p.Pass = host, port, f[0], strings.Join(all[1:n-2], ":")
	}
	return p, last
}
