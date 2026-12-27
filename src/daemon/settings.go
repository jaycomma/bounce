package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/url"
	"slices"
	"strings"
)

// settings are everything the user can change in the app. JSON names double as
// the keys for `bounce set <key> <value>` and POST /settings.
type settings struct {
	VolUp      string `json:"vol_up"`      // off, random, next, previous, fastest
	VolDown    string `json:"vol_down"`    // same
	PressMs    int    `json:"press_ms"`    // longest pause between the two presses
	KeepVolume bool   `json:"keep_volume"` // put the volume back after a shortcut
	Buzz       bool   `json:"buzz"`
	Banner     bool   `json:"banner"`

	RotateMin  int    `json:"rotate_min"`  // 0 = off
	RotateMode string `json:"rotate_mode"` // random or next
	Failover   bool   `json:"failover"`    // replace a proxy that stops answering
	FavOnly    bool   `json:"fav_only"`    // random/next/previous/fastest use favourites
	CutConns   bool   `json:"cut_conns"`   // close open connections on a switch

	API     bool   `json:"api"` // Clash API reachable from the local network
	APIPort int    `json:"api_port"`
	Dash    bool   `json:"dash"`    // serve the web remote at /ui
	Origins string `json:"origins"` // other dashboard sites that may call the API

	Share     bool   `json:"share"` // HTTP/SOCKS5 proxy for other devices on the Wi-Fi
	SharePort int    `json:"share_port"`
	SharePass string `json:"share_pass"`

	Blocked  string `json:"blocked"`   // sites that never load, separated by spaces
	Apps     bool   `json:"apps"`      // find out which app opened each connection
	ConnectS int    `json:"connect_s"` // how long to wait for a proxy

	FakeIP    bool   `json:"fakeip"` // names are looked up by the proxy itself
	DNS       string `json:"dns"`    // cloudflare, google, quad9, adguard, custom
	DNSCustom string `json:"dns_custom"`
	Boot      string `json:"boot"` // who looks up the proxy company's own hostname

	LAN bool `json:"lan"` // direct access to devices on the same Wi-Fi
	SSH bool `json:"ssh"` // answer SSH from the same Wi-Fi

	StartOn  bool   `json:"start_on"` // always turn on after the phone starts
	MTU      int    `json:"mtu"`
	TestURL  string `json:"test_url"`
	TestMs   int    `json:"test_ms"`
	LogLevel string `json:"log_level"`
	ShowIP   bool   `json:"show_ip"` // ask an IP lookup site (through the proxy) for the exit IP
}

func defaults() settings {
	return settings{VolUp: "off", VolDown: "off", PressMs: 450, KeepVolume: true, Buzz: true,
		RotateMode: "random", CutConns: true, API: false, APIPort: 9090, Dash: true, SharePort: 7890, Apps: true, ConnectS: 10, FakeIP: true, DNS: "cloudflare", Boot: "cloudflare",
		SSH: true, MTU: 1500, TestURL: "https://www.gstatic.com/generate_204", TestMs: 8000, LogLevel: "warn", ShowIP: true}
}

var dnsServers = map[string]string{"cloudflare": "1.1.1.1", "google": "8.8.8.8", "quad9": "9.9.9.9", "adguard": "94.140.14.14"}

func (s *settings) check() error {
	one := func(name, v string, ok ...string) error {
		if !slices.Contains(ok, v) {
			return fmt.Errorf("%s must be one of: %s", name, strings.Join(ok, ", "))
		}
		return nil
	}
	acts := []string{"off", "random", "next", "previous", "fastest"}
	s.DNSCustom = strings.TrimSpace(s.DNSCustom)
	s.Blocked, s.Origins = hosts(s.Blocked), strings.Join(strings.FieldsFunc(s.Origins, isSep), " ")
	if s.Share && s.SharePass == "" {
		s.SharePass = randHex(5)
	}
	var bad []error
	for _, h := range strings.Fields(s.Blocked) {
		bad = append(bad, when(!hostRe.MatchString(h) || !strings.Contains(h, "."), h+" is not a site name"))
	}
	for _, o := range strings.Fields(s.Origins) {
		x, err := url.Parse(o)
		bad = append(bad, when(err != nil || x.Host == "" || !strings.HasPrefix(x.Scheme, "http") || x.Path != "", "dashboard sites look like http://example.com, with nothing after the name"))
	}
	port := func(p int) bool { return p < 1024 || p > 65535 || p == 9191 || p == probePort }
	u, uerr := url.Parse(s.TestURL)
	return errors.Join(errors.Join(bad...),
		one("vol_up", s.VolUp, acts...), one("vol_down", s.VolDown, acts...),
		one("rotate_mode", s.RotateMode, "random", "next"),
		one("dns", s.DNS, "cloudflare", "google", "quad9", "adguard", "custom"),
		one("boot", s.Boot, "cloudflare", "google"),
		one("log_level", s.LogLevel, "error", "warn", "info", "debug"),
		when(s.PressMs < 200 || s.PressMs > 1500, "press_ms must be 200 to 1500"),
		when(s.RotateMin < 0 || s.RotateMin > 1440, "rotate_min must be 0 to 1440"),
		when(port(s.APIPort) || port(s.SharePort), "the port must be 1024 to 65535, and not 9191 or 9192"),
		when(s.APIPort == s.SharePort, "the Clash API and the shared proxy need different ports"),
		when(s.ConnectS < 3 || s.ConnectS > 60, "connect_s must be 3 to 60"),
		when(len(s.SharePass) > 64 || strings.ContainsAny(s.SharePass, " \t\r\n:@/"), "the password can't contain spaces or : @ /"),
		when(s.MTU < 1280 || s.MTU > 9000, "mtu must be 1280 to 9000"),
		when(s.TestMs < 1000 || s.TestMs > 30000, "test_ms must be 1000 to 30000"),
		when(uerr != nil || u.Host == "" || (u.Scheme != "https" && u.Scheme != "http"), "the test address must start with http:// or https://"),
		when(s.DNS == "custom" && !hostRe.MatchString(s.DNSCustom), "enter the custom DNS server first, as an address like 9.9.9.9 or a name like dns.example.com"),
	)
}

func isSep(r rune) bool {
	return r == ' ' || r == ',' || r == '\n' || r == '\r' || r == '\t' || r == ';'
}

// hosts turns pasted links and names into plain site names.
func hosts(v string) string {
	var out []string
	for _, f := range strings.FieldsFunc(strings.ToLower(v), isSep) {
		if _, r, ok := strings.Cut(f, "://"); ok {
			f = r
		}
		f, _, _ = strings.Cut(f, "/")
		f = strings.TrimPrefix(strings.Trim(strings.TrimPrefix(f, "*"), "."), "www.")
		if f != "" && !slices.Contains(out, f) {
			out = append(out, f)
		}
	}
	return strings.Join(out, " ")
}

func when(bad bool, msg string) error {
	if bad {
		return errors.New(msg)
	}
	return nil
}

func (s settings) dnsServer() string {
	if s.DNS == "custom" {
		return s.DNSCustom
	}
	return dnsServers[s.DNS]
}

func (s settings) buttons() bool { return s.VolUp != "off" || s.VolDown != "off" }

// coreKey changes when the proxy engine has to be restarted, pfKey when only
// the firewall has to be reloaded.
func (s settings) coreKey() string {
	return fmt.Sprint(s.CutConns, s.API, s.APIPort, s.Dash, s.FakeIP, s.dnsServer(), s.MTU, s.LogLevel, s.Origins, s.Share, s.SharePort, s.SharePass, s.Blocked, s.Apps, s.ConnectS)
}
func (s settings) pfKey() string { return fmt.Sprint(s.LAN, s.SSH, s.API, s.APIPort) }

// setSettings merges a JSON object into the settings and applies the result.
func (e *engine) setSettings(raw []byte) error {
	e.mu.Lock()
	old := e.st.Set
	n := old
	d := json.NewDecoder(bytes.NewReader(raw))
	d.DisallowUnknownFields()
	if err := d.Decode(&n); err != nil {
		e.mu.Unlock()
		if strings.Contains(err.Error(), "unknown field") {
			return errors.New("there is no setting with that name")
		}
		return errors.New("that value does not fit this setting")
	}
	if err := n.check(); err != nil {
		e.mu.Unlock()
		return err
	}
	return e.applyLocked(old, n, false)
}

// applyLocked is entered with e.mu held and releases it.
func (e *engine) applyLocked(old, n settings, restart bool) error {
	e.st.Set = n
	e.save()
	on := e.st.Enabled
	buttonsListen(n.buttons())
	if on && !restart && old.coreKey() == n.coreKey() && old.pfKey() != n.pfKey() {
		defer e.mu.Unlock()
		return e.pfUp(e.ips, e.ports)
	}
	e.mu.Unlock()
	if on && (restart || old.coreKey() != n.coreKey()) {
		return e.enable() // firewall stays up the whole time
	}
	return nil
}

func (e *engine) setSecret(v string) error {
	if v == "" {
		v = randHex(16)
	}
	if len(v) < 8 || len(v) > 128 || strings.ContainsAny(v, " \t\r\n") {
		return errors.New("use at least 8 characters and no spaces")
	}
	e.mu.Lock()
	e.st.Secret = v
	return e.applyLocked(e.st.Set, e.st.Set, true)
}

func (e *engine) clashAddr() string {
	return net.JoinHostPort("127.0.0.1", fmt.Sprint(e.st.Set.APIPort))
}
