package main

import (
	"bytes"
	"context"
	"encoding/binary"
	"fmt"
	"net"
	"os"
	"os/exec"
	"regexp"
	"sort"
	"strings"
	"sync/atomic"
	"syscall"
	"time"
	"unsafe"
)

const tunName = "utun66"

var pfTokenRe = regexp.MustCompile(`Token : (\d+)`)

// pfctl runs the firewall tool. On this jailbreak a freshly launched program
// occasionally hangs before it starts, so every launch is bounded and retried.
func pfctl(stdin string, args ...string) (string, error) {
	var out string
	var err error
	for try := 0; try < 4; try++ {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		c := exec.CommandContext(ctx, "/sbin/pfctl", args...)
		c.Env = append(os.Environ(), "_MSSafeMode=1", "_SubstituteSafeMode=1")
		c.WaitDelay = 500 * time.Millisecond
		if stdin != "" {
			c.Stdin = strings.NewReader(stdin)
		}
		var b bytes.Buffer
		c.Stdout, c.Stderr = &b, &b
		err = c.Run()
		out = b.String()
		hung := ctx.Err() != nil
		cancel()
		if !hung {
			return out, err
		}
	}
	return out, fmt.Errorf("pfctl did not respond")
}

// pfState reads the firewall straight from the kernel, without launching
// anything: whether it is running, and "count/version" of the live ruleset.
// The version changes on every load, so any outside change is noticed.
func pfState() (running bool, sum string) {
	fd, err := syscall.Open("/dev/pf", syscall.O_RDWR, 0)
	if err != nil {
		return false, ""
	}
	defer syscall.Close(fd)
	ioctl := func(req uintptr, p unsafe.Pointer) syscall.Errno {
		_, _, e := syscall.Syscall(syscall.SYS_IOCTL, uintptr(fd), req, uintptr(p))
		return e
	}
	var st [432]byte // struct pf_status on iOS 14
	if e := ioctl(0xC0000000|432<<16|'D'<<8|21, unsafe.Pointer(&st[0])); e != 0 {
		return false, e.Error()
	}
	running = binary.LittleEndian.Uint32(st[368:]) == 1
	// DIOCGETRULES: the ioctl number contains sizeof(struct pfioc_rule), which
	// Apple does not publish, so find it once and remember it.
	var buf [8192]byte
	try := func(size int) bool {
		clear(buf[:])
		return ioctl(uintptr(0xC0000000|size<<16|'D'<<8|6), unsafe.Pointer(&buf[0])) == 0
	}
	if n := int(pfRuleSize.Load()); n == 0 || !try(n) {
		found := false
		for size := 2064; size < 8192 && !found; size += 4 {
			if found = try(size); found {
				pfRuleSize.Store(int32(size))
			}
		}
		if !found {
			return running, ""
		}
	}
	return running, fmt.Sprintf("%d/%d", binary.LittleEndian.Uint32(buf[12:]), binary.LittleEndian.Uint32(buf[4:]))
}

var pfRuleSize atomic.Int32

// lanNets returns the subnets of the en* interfaces (used only for replies to
// SSH / the control port, never for general outbound traffic).
func lanNets() []string {
	var out []string
	ifs, _ := net.Interfaces()
	for _, i := range ifs {
		if !strings.HasPrefix(i.Name, "en") {
			continue
		}
		as, _ := i.Addrs()
		for _, a := range as {
			if n, ok := a.(*net.IPNet); ok && n.IP.To4() != nil && !n.IP.IsLinkLocalUnicast() {
				out = append(out, (&net.IPNet{IP: n.IP.Mask(n.Mask), Mask: n.Mask}).String())
			}
		}
	}
	return out
}

// pfRules: default is DROP on every interface. The only thing that may leave
// the phone is (a) root's TCP to the proxy servers, (b) DHCP, (c) replies to
// LAN SSH/control connections. Everything else must go into the tunnel.
func pfRules(ips []string, ports []int, s settings) string {
	var b strings.Builder
	list := func(name string, v []string) {
		fmt.Fprintf(&b, "table <%s> persist { %s }\n", name, strings.Join(v, " "))
	}
	list("proxies", ips)
	list("boot", nil)
	list("lan", lanNets())
	b.WriteString("set block-policy drop\n")
	b.WriteString("block drop all\n")
	b.WriteString("pass quick on lo0 all no state\n")
	fmt.Fprintf(&b, "pass quick on %s all no state\n", tunName)
	b.WriteString("pass out quick inet proto udp from any port 68 to any port 67 no state\n")
	b.WriteString("pass in quick inet proto udp from any port 67 to any port 68 no state\n")
	var in []int
	if s.SSH {
		in = append(in, 22)
	}
	if s.API {
		in = append(in, s.APIPort)
	}
	if s.Share {
		in = append(in, s.SharePort)
	}
	for _, x := range in {
		fmt.Fprintf(&b, "pass in quick inet proto tcp from <lan> to any port %d no state\n", x)
		fmt.Fprintf(&b, "pass out quick inet proto tcp from any port %d to <lan> no state\n", x)
	}
	if s.LAN { // devices on the same Wi-Fi, but never the router's DNS: that would leak names
		for _, x := range []string{"udp from any to <lan> port 53", "tcp from any to <lan> port 53", "udp from any to <lan> port 853", "tcp from any to <lan> port 853"} {
			b.WriteString("block drop out quick inet proto " + x + "\n")
		}
		b.WriteString("pass out quick inet from any to <lan> no state\n")
		b.WriteString("pass in quick inet from <lan> to <lan> no state\n")
		b.WriteString("pass out quick inet proto udp from any to 224.0.0.251 port 5353 no state\n") // finding printers, AirPlay
		b.WriteString("pass in quick inet proto udp from <lan> to 224.0.0.251 port 5353 no state\n")
		b.WriteString("pass out quick inet proto udp from any to 239.255.255.250 port 1900 no state\n")
	}
	b.WriteString("pass out quick inet proto tcp from any to <boot> port 443 user root keep state\n")
	sort.Ints(ports)
	for _, x := range ports {
		fmt.Fprintf(&b, "pass out quick inet proto tcp from any to <proxies> port %d user root keep state\n", x)
	}
	return b.String()
}

func (e *engine) pfUp(ips []string, ports []int) error {
	rules := pfRules(ips, ports, e.st.Set)
	// pfctl exits non-zero on iOS just because /etc/pf.os is missing, so trust
	// what the kernel reports back instead of the exit code.
	out, _ := pfctl(rules, "-f", "-")
	if err := pfVerify(rules, ips); err != nil {
		return fmt.Errorf("%v (%s)", err, lastLine(out))
	}
	if run, _ := pfState(); !run || e.st.PFToken == "" {
		out, err := pfctl("", "-E")
		if err != nil {
			return fmt.Errorf("pf enable: %s", strings.TrimSpace(out))
		}
		if m := pfTokenRe.FindStringSubmatch(out); m != nil {
			e.st.PFToken = m[1]
			e.save()
		}
	}
	if !pfOK() {
		return fmt.Errorf("firewall did not come up")
	}
	if _, e.pfSum = pfState(); e.pfSum == "" || strings.HasPrefix(e.pfSum, "0/") {
		return fmt.Errorf("could not read the firewall back from the kernel")
	}
	return nil
}

func (e *engine) pfDown() {
	pfctl("", "-F", "rules")
	pfctl("", "-F", "states")
	if e.st.PFToken != "" {
		pfctl("", "-X", e.st.PFToken)
		e.st.PFToken = ""
		e.save()
	}
}

func pfOK() bool {
	info, _ := pfctl("", "-s", "info")
	rules, _ := pfctl("", "-s", "rules")
	return strings.Contains(info, "Status: Enabled") && strings.Contains(rules, "block drop all") && strings.Contains(rules, tunName)
}

func pfReleaseStale(tok string) {
	if tok != "" {
		pfctl("", "-X", tok)
	}
}

// pfVerify reads the live ruleset and tables and requires an exact match.
func pfVerify(want string, ips []string) error {
	rules, _ := pfctl("", "-s", "rules")
	n, m := pfCount(rules), pfCount(want)
	if n != m || !strings.Contains(rules, "block drop all") {
		return fmt.Errorf("firewall rules incomplete: %d of %d", n, m)
	}
	uniq := map[string]bool{}
	for _, i := range ips {
		uniq[i] = true
	}
	tbl, _ := pfctl("", "-t", "proxies", "-T", "show")
	got := 0
	for _, l := range strings.Split(tbl, "\n") {
		if l = strings.TrimSpace(l); uniq[l] {
			got++
		}
	}
	if got != len(uniq) {
		return fmt.Errorf("firewall proxy table incomplete: %d of %d", got, len(uniq))
	}
	return nil
}

func pfCount(rules string) (n int) {
	for _, l := range strings.Split(rules, "\n") {
		if strings.HasPrefix(l, "pass ") || strings.HasPrefix(l, "block ") {
			n++
		}
	}
	return
}
