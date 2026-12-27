#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <sys/types.h>
#include <sys/sysctl.h>
int main(int ac, char **av) {
  if (ac == 4 && !strcmp(av[1], "set")) {
    unsigned v = (unsigned)strtoul(av[3], 0, 0), o = 0; size_t l = sizeof o;
    int r = sysctlbyname(av[2], &o, &l, &v, sizeof v);
    printf("%s: 0x%x -> 0x%x %s\n", av[2], o, v, r ? strerror(errno) : "ok"); return r != 0;
  }
  int q[24] = {0, 2}, oid[24]; size_t ol = 0; int n = 0;
  oid[0] = 1; n = 1;
  for (;;) {
    int nx[24]; size_t nl = sizeof nx; memcpy(q + 2, oid, n * 4);
    if (sysctl(q, n + 2, nx, &nl, 0, 0)) break;
    n = nl / 4; memcpy(oid, nx, nl);
    int m[24] = {0, 1}; memcpy(m + 2, oid, nl); char name[256]; size_t sl = sizeof name;
    if (sysctl(m, n + 2, name, &sl, 0, 0)) continue;
    int hit = 0; for (int i = 1; i < ac; i++) if (strstr(name, av[i])) hit = 1;
    if (!hit) continue;
    unsigned char b[64]; size_t bl = sizeof b; int r = sysctl(oid, n, b, &bl, 0, 0);
    if (!r && bl == 4) printf("%s = 0x%x\n", name, *(unsigned *)b); else printf("%s (%zu bytes%s)\n", name, bl, r ? ", err" : "");
  }
  (void)ol; return 0;
}