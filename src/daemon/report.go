package main

import (
	"fmt"
	"regexp"
	"strings"
)

var (
	ipRe    = regexp.MustCompile(`\b\d{1,3}(\.\d{1,3}){3}\b`)
	ip6Re   = regexp.MustCompile(`(?i)\b[0-9a-f]{0,4}(:[0-9a-f]{0,4}){3,7}\b`)
	nameRe  = regexp.MustCompile(`(?i)\b([a-z0-9_-]+\.)+[a-z][a-z0-9-]+\b`)
	plainRe = regexp.MustCompile(`^Proxy \d+\+*$`)
	listRe  = regexp.MustCompile(`(?m)((?:Added|Using) list |Protection on: |Engine restarted: ).*$`) // also lists that are gone by now
)

// report is what someone can paste into a public bug report: settings and the
// end of both logs, without addresses, site names, proxies, lists or passwords.
func (e *engine) report() string {
	e.mu.Lock()
	hide := []string{e.st.Secret, "[secret]", e.st.Probe, "[secret]"}
	if p := e.st.Set.SharePass; p != "" {
		hide = append(hide, p, "[secret]")
	}
	total := 0
	for _, g := range e.groups {
		hide = append(hide, g.Name, "[list]")
		total += len(g.Proxies)
		for _, p := range g.Proxies {
			if !plainRe.MatchString(p.Tag) {
				hide = append(hide, p.Tag, "[proxy]")
			}
			for _, v := range []string{p.Pass, p.User, p.Server} {
				if len(v) > 2 {
					hide = append(hide, v, "[proxy login]")
				}
			}
		}
	}
	s, core, phase, msg := e.st.Set, e.coreVer, e.phase, e.errMsg
	lists := len(e.groups)
	e.mu.Unlock()
	for i := 0; i < len(hide); i += 2 { // an empty name would match everywhere
		if hide[i] == "" {
			hide[i] = "\x00"
		}
	}
	e.logMu.Lock()
	hist := e.log[max(0, len(e.log)-15):]
	text := listRe.ReplaceAllString(strings.Join(hist, "\n"), "${1}[list]")
	e.logMu.Unlock()
	eng := strings.Split(strings.TrimSpace(engineLog()), "\n")
	text += "\n\nEngine log:\n" + strings.Join(eng[max(0, len(eng)-20):], "\n")
	clean := strings.NewReplacer(hide...).Replace(msg + "\x01" + text)
	for _, r := range []struct {
		re *regexp.Regexp
		to string
	}{{ipRe, "[ip]"}, {ip6Re, "[ip]"}, {nameRe, "[site]"}} {
		clean = r.re.ReplaceAllString(clean, r.to)
	}
	msg, text, _ = strings.Cut(clean, "\x01")
	return fmt.Sprintf("State: %s %s\nEngine: %s\nLists: %d, proxies: %d\nDNS: %s, names at the proxy: %v, MTU %d, share: %v, Clash API: %v, local network: %v\n\nHistory:\n%s\n",
		phase, msg, cmpOr(core, "not started yet"), lists, total, s.DNS, s.FakeIP, s.MTU, s.Share, s.API, s.LAN, text)
}
