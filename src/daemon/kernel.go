package main

/*
#cgo LDFLAGS: -framework CoreFoundation
#include <stdlib.h>
#include <sys/types.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <net/if.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <dlfcn.h>
#include <CoreFoundation/CoreFoundation.h>
typedef void *(*wcreate_t)(CFAllocatorRef, int);
typedef int (*wset_t)(void *, int);
typedef int (*wget_t)(void *);
// on: 0/1 sets Wi-Fi power, -1 reads it
static int pg_wifi(int on) {
  static void *m; static wset_t set; static wget_t get;
  if (!m) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MobileWiFi.framework/MobileWiFi", RTLD_NOW);
    if (!h) return -10;
    wcreate_t c = (wcreate_t)dlsym(h, "WiFiManagerClientCreate");
    set = (wset_t)dlsym(h, "WiFiManagerClientSetPower"); get = (wget_t)dlsym(h, "WiFiManagerClientGetPower");
    if (!c || !set || !get) return -11;
    m = c(NULL, 0); if (!m) return -12;
  }
  if (on >= 0) set(m, on);
  return get(m);
}
extern int memorystatus_control(unsigned cmd, int pid, unsigned flags, void *buf, size_t len);
static int pg_mem(int pid, int mb) {
  struct { int active; unsigned aattr; int inactive; unsigned iattr; } lim = { mb, 0, mb, 0 };
  struct { int prio; unsigned long long user; } pr = { 120, 0 };
  int e = memorystatus_control(7, pid, 0, &lim, sizeof lim) ? errno : 0;
  memorystatus_control(2, pid, 0, &pr, sizeof pr);
  return e;
}
static int pg_sysctl_get(const char *n) { int v = -1; size_t l = sizeof v; return sysctlbyname(n, &v, &l, 0, 0) ? -1 : v; }
static int pg_sysctl_set(const char *n, int v) { return sysctlbyname(n, 0, 0, &v, sizeof v) ? errno : 0; }
static long pg_boot(void) { struct timeval t = {0}; size_t l = sizeof t; int m[2] = {CTL_KERN, KERN_BOOTTIME}; sysctl(m, 2, &t, &l, 0, 0); return t.tv_sec; }
static int pg_if_updown(const char *n, int up) {
  struct ifreq r; memset(&r, 0, sizeof r); strlcpy(r.ifr_name, n, sizeof r.ifr_name);
  int s = socket(AF_INET, SOCK_DGRAM, 0), e = 0;
  if (ioctl(s, SIOCGIFFLAGS, &r)) e = errno;
  else { if (up) r.ifr_flags |= IFF_UP; else r.ifr_flags &= ~IFF_UP; if (ioctl(s, SIOCSIFFLAGS, &r)) e = errno; }
  close(s); return e;
}
*/
import "C"

import (
	"fmt"
	"time"
	"unsafe"
)

// iOS runs Network.framework connections in a user-space stack (Skywalk) that
// never passes through pf. With this switch at 0 those apps fall back to
// ordinary sockets, which pf does see. Without it the kill switch has a hole.
const fastPath = "net.link.generic.system.enable_netagent"

func fastPathOn() bool {
	n := C.CString(fastPath)
	defer C.free(unsafe.Pointer(n))
	return C.pg_sysctl_get(n) != 0
}

func setFastPath(on bool) error {
	n := C.CString(fastPath)
	defer C.free(unsafe.Pointer(n))
	v := C.int(0)
	if on {
		v = 1
	}
	if e := C.pg_sysctl_set(n, v); e != 0 {
		return fmt.Errorf("could not change the kernel network switch (%d)", int(e))
	}
	if fastPathOn() != on {
		return fmt.Errorf("the kernel network switch did not change")
	}
	return nil
}

func ifUpDown(name string, up bool) error {
	n := C.CString(name)
	defer C.free(unsafe.Pointer(n))
	v := C.int(0)
	if up {
		v = 1
	}
	if e := C.pg_if_updown(n, v); e != 0 {
		return fmt.Errorf("%s: errno %d", name, int(e))
	}
	return nil
}
func wifiPower() int { return int(C.pg_wifi(-1)) }

// cycleWifi turns Wi-Fi fully off and on, which destroys every connection that
// was opened before the firewall could see it. It always ends with Wi-Fi on.
func cycleWifi() error {
	if wifiPower() != 1 {
		return nil // already off (or unavailable): nothing old can be alive on it
	}
	C.pg_wifi(0)
	time.Sleep(2500 * time.Millisecond)
	for i := 0; i < 5; i++ {
		if C.pg_wifi(1) == 1 {
			break
		}
		time.Sleep(time.Second)
	}
	if p := wifiPower(); p != 1 {
		return fmt.Errorf("Wi-Fi did not come back on (%d)", p)
	}
	for i := 0; i < 60; i++ { // wait for an address
		if len(lanNets()) > 0 {
			return nil
		}
		time.Sleep(250 * time.Millisecond)
	}
	return fmt.Errorf("Wi-Fi is on but not connected")
}
func wifiSet(on bool) {
	v := C.int(0)
	if on {
		v = 1
	}
	C.pg_wifi(v)
}

// raiseMemory lifts the small default cap iOS puts on system services and keeps
// the process off the front of the low-memory kill list.
func raiseMemory(pid, mb int) error {
	if e := C.pg_mem(C.int(pid), C.int(mb)); e != 0 {
		return fmt.Errorf("memory limit for %d not raised: errno %d", pid, int(e))
	}
	return nil
}

func bootTime() int64 { return int64(C.pg_boot()) }
