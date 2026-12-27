package main

import (
	"encoding/binary"
	"fmt"
	"net"
	"sort"
	"strings"
	"syscall"
	"time"
	"unsafe"
)

type flow struct {
	Iface string `json:"iface"`
	Proto string `json:"proto"`
	Dst   string `json:"dst"`
	Port  int    `json:"port"`
	Count int    `json:"packets"`
	Kind  string `json:"kind"` // proxy, lan-reply, lan, dhcp, lookup, LEAK
	Note  string `json:"note,omitempty"`
}

type ifreq struct {
	name [16]byte
	_    [16]byte
}

func bpfOpen(iface string) (int, int, error) {
	var fd int
	var err error
	for i := 0; i < 64; i++ {
		fd, err = syscall.Open(fmt.Sprintf("/dev/bpf%d", i), syscall.O_RDWR, 0)
		if err == nil {
			break
		}
		if err == syscall.ENOENT {
			return 0, 0, err
		}
	}
	if err != nil {
		return 0, 0, err
	}
	io := func(req uintptr, p unsafe.Pointer) error {
		if _, _, e := syscall.Syscall(syscall.SYS_IOCTL, uintptr(fd), req, uintptr(p)); e != 0 {
			return e
		}
		return nil
	}
	blen := uint32(1 << 19)
	io(syscall.BIOCSBLEN, unsafe.Pointer(&blen))
	var r ifreq
	copy(r.name[:], iface)
	if err = io(syscall.BIOCSETIF, unsafe.Pointer(&r)); err != nil {
		syscall.Close(fd)
		return 0, 0, err
	}
	one := uint32(1)
	// no BIOCIMMEDIATE: let the kernel batch packets (300 ms) instead of waking us for each one
	io(syscall.BIOCSSEESENT, unsafe.Pointer(&one))
	tv := syscall.Timeval{Sec: 0, Usec: 300000}
	io(syscall.BIOCSRTIMEOUT, unsafe.Pointer(&tv))
	var dlt uint32
	io(syscall.BIOCGDLT, unsafe.Pointer(&dlt))
	io(syscall.BIOCGBLEN, unsafe.Pointer(&blen))
	return fd, int(dlt)<<24 | int(blen), nil
}

// sniff records every packet LEAVING the physical interfaces and classifies it.
func sniff(d time.Duration, a allowed) ([]flow, map[string]string) {
	notes := map[string]string{}
	type res struct {
		f map[flow]int
	}
	var names []string
	ifs, _ := net.Interfaces()
	mine := map[string]bool{}
	for _, i := range ifs {
		as, _ := i.Addrs()
		for _, a := range as {
			if n, ok := a.(*net.IPNet); ok {
				mine[n.IP.String()] = true
			}
		}
		if (strings.HasPrefix(i.Name, "en") || strings.HasPrefix(i.Name, "pdp_ip")) && i.Flags&net.FlagUp != 0 {
			names = append(names, i.Name)
		}
	}
	ch := make(chan res, len(names))
	for _, n := range names {
		fd, packed, err := bpfOpen(n)
		if err != nil {
			notes[n] = err.Error()
			ch <- res{}
			continue
		}
		notes[n] = "watched"
		go func(n string, fd, dlt, blen int) {
			defer syscall.Close(fd)
			out := map[flow]int{}
			buf := make([]byte, blen)
			end := time.Now().Add(d)
			for time.Now().Before(end) {
				k, err := syscall.Read(fd, buf)
				if err != nil || k <= 0 {
					continue
				}
				for off := 0; off+18 <= k; {
					capl := int(binary.LittleEndian.Uint32(buf[off+8:]))
					hdr := int(binary.LittleEndian.Uint16(buf[off+16:]))
					if off+hdr+capl > k {
						break
					}
					if f, ok := decode(buf[off+hdr:off+hdr+capl], dlt, mine); ok {
						f.Iface = n
						out[f]++
					}
					off += (hdr + capl + 3) &^ 3
				}
			}
			ch <- res{out}
		}(n, fd, packed>>24, packed&0xffffff)
	}
	lan := []*net.IPNet{}
	for _, l := range lanNets() {
		_, x, _ := net.ParseCIDR(l)
		lan = append(lan, x)
	}
	var all []flow
	for i := range names {
		r := <-ch
		if i == 0 && a.lookups != nil {
			a.lookups()
		}
		for f, c := range r.f {
			sport := 0
			if i := strings.IndexByte(f.Kind, ':'); i >= 0 {
				fmt.Sscan(f.Kind[i+1:], &sport)
			}
			f.Count = c
			ip := net.ParseIP(f.Dst)
			inLan := false
			for _, l := range lan {
				inLan = inLan || l.Contains(ip)
			}
			switch {
			case f.Proto == "tcp" && a.proxies[f.Dst] && a.ports[f.Port]:
				f.Kind = "proxy"
			case f.Proto == "tcp" && inLan && a.serve[sport]:
				f.Kind = "lan-reply"
			case a.lan && inLan && f.Port != 53 && f.Port != 853,
				a.lan && f.Proto == "udp" && f.Dst == "224.0.0.251" && f.Port == 5353,
				a.lan && f.Proto == "udp" && f.Dst == "239.255.255.250" && f.Port == 1900:
				f.Kind = "lan"
			case f.Proto == "udp" && f.Port == 67:
				f.Kind = "dhcp"
			case f.Proto == "tcp" && f.Port == 443 && ownLookup(f.Dst, sport):
				f.Kind = "lookup" // the proxy company's hostname, see resolve
			default:
				f.Kind = "LEAK"
				f.Note += fmt.Sprintf(" from port %d", sport)
			}
			if f.Kind != "LEAK" {
				f.Note = ""
			}
			all = append(all, f)
		}
	}
	merged := map[flow]int{}
	for _, f := range all {
		c := f.Count
		f.Count = 0
		if f.Kind == "lan-reply" {
			f.Port = 0
		}
		merged[f] += c
	}
	all = all[:0]
	for f, c := range merged {
		f.Count = c
		all = append(all, f)
	}
	sort.Slice(all, func(i, j int) bool {
		if (all[i].Kind == "LEAK") != (all[j].Kind == "LEAK") {
			return all[i].Kind == "LEAK"
		}
		return all[i].Count > all[j].Count
	})
	return all, notes
}

// decode returns the flow of an outgoing IP packet; Kind temporarily holds ":sport".
func decode(p []byte, dlt int, mine map[string]bool) (flow, bool) {
	var f flow
	switch dlt {
	case 1: // Ethernet
		if len(p) < 14 {
			return f, false
		}
		et := binary.BigEndian.Uint16(p[12:])
		if et != 0x0800 && et != 0x86dd {
			return f, false
		}
		p = p[14:]
	case 0: // NULL/loopback
		if len(p) < 4 {
			return f, false
		}
		p = p[4:]
	}
	if len(p) < 20 {
		return f, false
	}
	var src, dst net.IP
	var proto byte
	var l4 []byte
	if p[0]>>4 == 4 {
		h := int(p[0]&15) * 4
		if len(p) < h {
			return f, false
		}
		src, dst, proto, l4 = net.IP(p[12:16]), net.IP(p[16:20]), p[9], p[h:]
	} else if p[0]>>4 == 6 && len(p) >= 40 {
		src, dst, proto, l4 = net.IP(p[8:24]), net.IP(p[24:40]), p[6], p[40:]
	} else {
		return f, false
	}
	if !mine[src.String()] {
		return f, false
	}
	f.Dst = dst.String()
	switch proto {
	case 6:
		f.Proto = "tcp"
	case 17:
		f.Proto = "udp"
	case 1, 58:
		f.Proto = "icmp"
	default:
		f.Proto = fmt.Sprint("ip", proto)
	}
	if (proto == 6 || proto == 17) && len(l4) >= 4 {
		f.Kind = fmt.Sprintf(":%d", binary.BigEndian.Uint16(l4))
		f.Port = int(binary.BigEndian.Uint16(l4[2:]))
		if proto == 6 && len(l4) >= 14 {
			for i, c := range "FSRPA" {
				if l4[13]&(1<<i) != 0 {
					f.Note += string(c)
				}
			}
		}
	}
	return f, true
}
