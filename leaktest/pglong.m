// Keeps one Wi-Fi-bound Network.framework UDP flow open and one long TCP flow,
// sending every 500 ms, and prints a timeline of which seconds got answers.
#import <Foundation/Foundation.h>
#import <Network/Network.h>
int main(int ac, char **av) { @autoreleasepool {
  int secs = ac > 1 ? atoi(av[1]) : 30; setvbuf(stdout, 0, _IOLBF, 0);
  static char line[2][256]; memset(line, '.', sizeof line);
  NSDate *t0 = NSDate.date; dispatch_queue_t q = dispatch_queue_create("q", 0);
  static nw_connection_t cs[2];
  for (int i = 0; i < 2; i++) {
    nw_parameters_t p = nw_parameters_create_secure_udp(NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION);
    if (i) nw_parameters_set_required_interface_type(p, nw_interface_type_wifi);
    nw_connection_t c = nw_connection_create(nw_endpoint_create_host(i ? "1.0.0.1" : "9.9.9.9", "53"), p); cs[i] = c;
    nw_connection_set_queue(c, q); nw_connection_start(c);
    __block void (^rx)(void); rx = ^{ nw_connection_receive_message(c, ^(dispatch_data_t d, nw_content_context_t x, bool f, nw_error_t e) {
      int s = (int)-t0.timeIntervalSinceNow; if (d && s < 250) line[i][s] = '#'; if (!e) rx(); }); }; rx();
  }
  dispatch_source_t tm = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
  dispatch_source_set_timer(tm, DISPATCH_TIME_NOW, NSEC_PER_SEC / 2, 0);
  dispatch_source_set_event_handler(tm, ^{ unsigned char dq[] = {7, 7, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 7, 'e', 'x', 'a', 'm', 'p', 'l', 'e', 3, 'c', 'o', 'm', 0, 0, 1, 0, 1};
    for (int i = 0; i < 2; i++) nw_connection_send(cs[i], dispatch_data_create(dq, sizeof dq, q, DISPATCH_DATA_DESTRUCTOR_DEFAULT), NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT, true, ^(nw_error_t e) {}); });
  dispatch_resume(tm); [NSThread sleepForTimeInterval:secs];
  printf("ordinary flow opened before ON : %.*s\n", secs, line[0]); printf("wifi-bound flow opened before ON: %.*s\n", secs, line[1]);
} return 0; }