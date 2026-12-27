package main

/*
#cgo LDFLAGS: -framework CoreFoundation -framework SystemConfiguration
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
typedef const void *StoreRef;
typedef StoreRef (*create_t)(CFAllocatorRef, CFStringRef, void *, void *);
typedef Boolean (*set_t)(StoreRef, CFStringRef, CFPropertyListRef);
typedef Boolean (*rm_t)(StoreRef, CFStringRef);
typedef CFPropertyListRef (*copy_t)(StoreRef, CFStringRef);
typedef CFArrayRef (*list_t)(StoreRef, CFStringRef);
static void *sym(const char *n) { return dlsym(RTLD_DEFAULT, n); }
static StoreRef store(void) {
  static StoreRef s;
  if (!s) { create_t c = (create_t)sym("SCDynamicStoreCreate"); if (c) s = c(NULL, CFSTR("bounced"), NULL, NULL); }
  return s;
}
#define SVC "State:/Network/Service/com.bouncetweak.bounce/"
static CFStringRef str(const char *c) { return CFStringCreateWithCString(NULL, c, kCFStringEncodingUTF8); }
static CFArrayRef arr(CFTypeRef v) { return CFArrayCreate(NULL, &v, 1, &kCFTypeArrayCallBacks); }
static int pg_dns_set(const char *server, const char *addr, const char *ifname, int primary) {
  StoreRef s = store(); set_t set = (set_t)sym("SCDynamicStoreSetValue");
  if (!s || !set) return -1;
  CFMutableDictionaryRef d = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
  int zero = 1; CFNumberRef order = CFNumberCreate(NULL, kCFNumberIntType, &zero);
  CFDictionarySetValue(d, CFSTR("ServerAddresses"), arr(str(server)));
  CFDictionarySetValue(d, CFSTR("SupplementalMatchDomains"), arr(CFSTR("")));
  CFDictionarySetValue(d, CFSTR("SupplementalMatchOrders"), arr(order));
  int ok = set(s, CFSTR(SVC "DNS"), d);
  if (primary) {
    CFMutableDictionaryRef v = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFDictionarySetValue(v, CFSTR("Addresses"), arr(str(addr)));
    CFDictionarySetValue(v, CFSTR("DestAddresses"), arr(str(server)));
    CFDictionarySetValue(v, CFSTR("Router"), str(server));
    CFDictionarySetValue(v, CFSTR("InterfaceName"), str(ifname));
    int one = 1; CFDictionarySetValue(v, CFSTR("OverridePrimary"), CFNumberCreate(NULL, kCFNumberIntType, &one));
    ok = ok && set(s, CFSTR(SVC "IPv4"), v);
  }
  return ok ? 0 : -2;
}
static int pg_dns_clear(void) {
  StoreRef s = store(); rm_t rm = (rm_t)sym("SCDynamicStoreRemoveValue");
  if (!s || !rm) return -1;
  rm(s, CFSTR(SVC "IPv4")); rm(s, CFSTR(SVC "DNS")); return 0;
}
static char *pg_copy(const char *key) {
  StoreRef s = store(); copy_t cp = (copy_t)sym("SCDynamicStoreCopyValue");
  if (!s || !cp) return NULL;
  CFPropertyListRef v = cp(s, str(key));
  if (!v) return NULL;
  CFDataRef x = CFPropertyListCreateData(NULL, v, kCFPropertyListXMLFormat_v1_0, 0, NULL);
  if (!x) return NULL;
  CFIndex n = CFDataGetLength(x); char *o = malloc(n + 1);
  memcpy(o, CFDataGetBytePtr(x), n); o[n] = 0; return o;
}
static char *pg_list(const char *pat) {
  StoreRef s = store(); list_t ls = (list_t)sym("SCDynamicStoreCopyKeyList");
  if (!s || !ls) return NULL;
  CFArrayRef a = ls(s, str(pat)); if (!a) return NULL;
  CFStringRef j = CFStringCreateByCombiningStrings(NULL, a, CFSTR("\n"));
  CFIndex m = CFStringGetMaximumSizeForEncoding(CFStringGetLength(j), kCFStringEncodingUTF8) + 1;
  char *o = malloc(m); CFStringGetCString(j, o, m, kCFStringEncodingUTF8); return o;
}
*/
import "C"

import (
	"fmt"
	"unsafe"
)

func dnsSet(server, addr, iface string, primary bool) error {
	a, b, c := C.CString(server), C.CString(addr), C.CString(iface)
	defer C.free(unsafe.Pointer(a))
	defer C.free(unsafe.Pointer(b))
	defer C.free(unsafe.Pointer(c))
	p := C.int(0)
	if primary {
		p = 1
	}
	if r := C.pg_dns_set(a, b, c, p); r != 0 {
		return fmt.Errorf("system DNS not set (%d)", int(r))
	}
	return nil
}
func dnsClear() { C.pg_dns_clear() }
func scGet(key string) string {
	k := C.CString(key)
	defer C.free(unsafe.Pointer(k))
	if s := C.pg_copy(k); s != nil {
		defer C.free(unsafe.Pointer(s))
		return C.GoString(s)
	}
	return ""
}
func scList(pat string) string {
	k := C.CString(pat)
	defer C.free(unsafe.Pointer(k))
	if s := C.pg_list(k); s != nil {
		defer C.free(unsafe.Pointer(s))
		return C.GoString(s)
	}
	return ""
}
