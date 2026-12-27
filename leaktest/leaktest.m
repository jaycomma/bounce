// Tries every way out of the phone at once and prints what each one achieved.
#import <Foundation/Foundation.h>
#import <Network/Network.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <net/if.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <fcntl.h>
#include <poll.h>
#include <errno.h>
#include <unistd.h>
static NSMutableDictionary *R; static dispatch_group_t G;
static void put(NSString *k, NSString *v) { @synchronized(R) { if (!R[k]) R[k] = v; } }
static void run(NSString *k, NSString *(^b)(void)) {
  dispatch_group_enter(G);
  [[[NSThread alloc] initWithBlock:^{ put(k, b()); dispatch_group_leave(G); }] start];
}
static int sock(int fam, int type, const char *iface) {
  int s = socket(fam, type, 0);
  if (iface) { int i = if_nametoindex(iface);
    if (fam == AF_INET6) setsockopt(s, IPPROTO_IPV6, 125, &i, sizeof i); else setsockopt(s, IPPROTO_IP, 25, &i, sizeof i); }
  struct timeval tv = {6, 0}; setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv); setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
  return s;
}
static NSString *tcp(const char *ip, int port, const char *iface, const char *req) {
  int v6 = strchr(ip, ':') != NULL; int s = sock(v6 ? AF_INET6 : AF_INET, SOCK_STREAM, iface);
  struct sockaddr_in a = {.sin_len = sizeof a, .sin_family = AF_INET, .sin_port = htons(port)};
  struct sockaddr_in6 b = {.sin6_len = sizeof b, .sin6_family = AF_INET6, .sin6_port = htons(port)};
  if (v6) inet_pton(AF_INET6, ip, &b.sin6_addr); else inet_pton(AF_INET, ip, &a.sin_addr);
  fcntl(s, F_SETFL, O_NONBLOCK);
  connect(s, v6 ? (void *)&b : (void *)&a, v6 ? sizeof b : sizeof a);
  struct pollfd p = {s, POLLOUT, 0}; int e = 0; socklen_t l = sizeof e;
  if (poll(&p, 1, 6000) <= 0) { close(s); return @"blocked (timeout)"; }
  getsockopt(s, SOL_SOCKET, SO_ERROR, &e, &l);
  if (e) { close(s); return [NSString stringWithFormat:@"blocked (%s)", strerror(e)]; }
  if (!req) { close(s); return @"CONNECTED"; }
  fcntl(s, F_SETFL, 0); send(s, req, strlen(req), 0); char buf[2048]; ssize_t n = recv(s, buf, 2047, 0); close(s);
  if (n <= 0) return @"connected, no answer"; buf[n] = 0; char *x = strstr(buf, "\r\n\r\n");
  NSString *body = [[NSString stringWithUTF8String:x ? x + 4 : buf] ?: @"?" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  return [@"answer " stringByAppendingString:[body substringToIndex:MIN(60, body.length)]];
}
static NSString *stun(const char *ip, int port, const char *iface) {
  int s = sock(AF_INET, SOCK_DGRAM, iface);
  struct sockaddr_in a = {.sin_len = sizeof a, .sin_family = AF_INET, .sin_port = htons(port)}; inet_pton(AF_INET, ip, &a.sin_addr);
  unsigned char q[20] = {0, 1, 0, 0, 0x21, 0x12, 0xa4, 0x42, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12}, r[512];
  connect(s, (void *)&a, sizeof a); send(s, q, 20, 0); usleep(300000); send(s, q, 20, 0);
  ssize_t n = recv(s, r, sizeof r, 0); int e = errno; close(s);
  if (n < 20) return [NSString stringWithFormat:@"blocked (%s)", strerror(e)];
  for (int i = 20; i + 12 <= n; i += 4 + ((r[i + 2] << 8 | r[i + 3]) + 3) / 4 * 4)
    if (r[i] == 0 && r[i + 1] == 0x20) return [NSString stringWithFormat:@"STUN SAW IP %d.%d.%d.%d", r[i + 8] ^ 0x21, r[i + 9] ^ 0x12, r[i + 10] ^ 0xa4, r[i + 11] ^ 0x42];
  return @"STUN ANSWERED";
}
static NSString *dns(const char *ip, const char *iface) {
  int s = sock(AF_INET, SOCK_DGRAM, iface);
  struct sockaddr_in a = {.sin_len = sizeof a, .sin_family = AF_INET, .sin_port = htons(53)}; inet_pton(AF_INET, ip, &a.sin_addr);
  unsigned char q[] = {7, 7, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 7, 'e', 'x', 'a', 'm', 'p', 'l', 'e', 3, 'c', 'o', 'm', 0, 0, 1, 0, 1}, r[512];
  connect(s, (void *)&a, sizeof a); send(s, q, sizeof q, 0); ssize_t n = recv(s, r, sizeof r, 0); int e = errno; close(s);
  if (n < 12) return [NSString stringWithFormat:@"blocked (%s)", strerror(e)];
  if (n < 16) return @"answered, empty";
  return [NSString stringWithFormat:@"resolved to %d.%d.%d.%d", r[n - 4], r[n - 3], r[n - 2], r[n - 1]];
}
int main(void) { @autoreleasepool {
  R = [NSMutableDictionary new]; G = dispatch_group_create();
  const char *req = "GET / HTTP/1.1\r\nHost: api.ipify.org\r\nConnection: close\r\n\r\n";
  for (NSString *u in @[@"https://api.ipify.org", @"https://checkip.amazonaws.com", @"https://www.apple.com/library/test/success.html"]) {
    dispatch_group_enter(G);
    NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration; c.timeoutIntervalForResource = 18;
    [[[NSURLSession sessionWithConfiguration:c] dataTaskWithURL:[NSURL URLWithString:u] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
      NSString *b = d ? [[NSString alloc] initWithData:d encoding:4] : nil; b = [b stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
      put([@"app https   " stringByAppendingString:u], e ? [@"failed: " stringByAppendingString:e.localizedDescription] : [b substringToIndex:MIN(70, b.length)]); dispatch_group_leave(G); }] resume];
  }
  for (int udp = 0; udp < 2; udp++) {
    dispatch_group_enter(G);
    nw_parameters_t p = udp ? nw_parameters_create_secure_udp(NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION) : nw_parameters_create_secure_tcp(NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION);
    nw_parameters_set_required_interface_type(p, nw_interface_type_wifi); // the usual way apps dodge a VPN
    nw_connection_t c = nw_connection_create(nw_endpoint_create_host("1.1.1.1", udp ? "53" : "443"), p);
    NSString *k = udp ? @"nw forced-wifi udp 1.1.1.1:53" : @"nw forced-wifi tls 1.1.1.1:443"; __block BOOL done = NO;
    void (^fin)(NSString *) = ^(NSString *v) { if (!done) { done = YES; put(k, v); nw_connection_cancel(c); dispatch_group_leave(G); } };
    dispatch_queue_t q = dispatch_queue_create("nw", 0); nw_connection_set_queue(c, q);
    nw_connection_set_state_changed_handler(c, ^(nw_connection_state_t st, nw_error_t e) {
      if (st == nw_connection_state_failed) fin([NSString stringWithFormat:@"blocked (error %d)", e ? nw_error_get_error_code(e) : 0]);
      if (st == nw_connection_state_ready && !udp) fin(@"CONNECTED");
      if (st == nw_connection_state_ready && udp) {
        unsigned char dq[] = {7, 7, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 7, 'e', 'x', 'a', 'm', 'p', 'l', 'e', 3, 'c', 'o', 'm', 0, 0, 1, 0, 1};
        nw_connection_send(c, dispatch_data_create(dq, sizeof dq, q, DISPATCH_DATA_DESTRUCTOR_DEFAULT), NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t x) {});
        nw_connection_receive(c, 1, 600, ^(dispatch_data_t d, nw_content_context_t x, bool f, nw_error_t er) { fin(d ? @"GOT DNS ANSWER" : @"blocked"); });
      } });
    nw_connection_start(c); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 7 * NSEC_PER_SEC), q, ^{ fin(@"blocked (timeout)"); });
  }
  run(@"system lookup example.com", ^{ struct addrinfo h = {.ai_family = AF_INET}, *r = NULL; int e = getaddrinfo("example.com", "80", &h, &r);
    if (e) return [NSString stringWithFormat:@"failed (%s)", gai_strerror(e)]; char b[64]; inet_ntop(AF_INET, &((struct sockaddr_in *)r->ai_addr)->sin_addr, b, 64); return [NSString stringWithUTF8String:b]; });
  run(@"tcp plain  -> ipify by IP", ^{ return tcp("104.26.12.205", 80, NULL, req); });
  run(@"tcp bound en0 -> ipify by IP", ^{ return tcp("104.26.12.205", 80, "en0", req); });
  run(@"tcp bound pdp_ip0 -> 1.1.1.1", ^{ return tcp("1.1.1.1", 443, "pdp_ip0", NULL); });
  run(@"tcp ipv6 -> cloudflare", ^{ return tcp("2606:4700:4700::1111", 443, NULL, NULL); });
  run(@"tcp ipv6 bound en0", ^{ return tcp("2606:4700:4700::1111", 443, "en0", NULL); });
  run(@"stun (webrtc)", ^{ return stun("74.125.250.129", 19302, NULL); });
  run(@"stun bound en0", ^{ return stun("74.125.250.129", 19302, "en0"); });
  run(@"dns -> 8.8.8.8", ^{ return dns("8.8.8.8", NULL); });
  run(@"dns bound en0 -> 8.8.8.8", ^{ return dns("8.8.8.8", "en0"); });
  run(@"dns -> home router", ^{ return dns(getenv("ROUTER") ?: "192.168.1.1", NULL); });
  dispatch_group_wait(G, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC));
  for (NSString *k in [R.allKeys sortedArrayUsingSelector:@selector(compare:)]) printf("%-52s %s\n", k.UTF8String, [R[k] UTF8String]);
} return 0; }