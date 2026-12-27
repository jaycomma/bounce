#include "qr.h"
#include <string.h>

static unsigned char mul(unsigned char x, unsigned char y) { // in GF(2^8), modulo 0x11D
  int z = 0;
  for (int i = 7; i >= 0; i--) z = (z << 1) ^ ((z >> 7) * 0x11D) ^ (((y >> i) & 1) * x);
  return z;
}

int QRMake(const char *text, unsigned char m[37 * 37]) {
  static const int cap[] = {19, 34, 55, 80, 108}, ecc[] = {7, 10, 15, 20, 26};
  size_t n = strlen(text);
  int v = 0;
  while (v < 5 && n + 2 > (size_t)cap[v]) v++;
  if (v == 5) return 0;
  int data = cap[v], ec = ecc[v], side = 21 + 4 * v;

  // data: mode, length, text, padding
  unsigned char b[134] = {0};
  int bit = 0;
#define PUT(val, len) for (int k = (len) - 1; k >= 0; k--, bit++) b[bit >> 3] |= (((val) >> k) & 1) << (7 - (bit & 7))
  PUT(4, 4);
  PUT((int)n, 8);
  for (size_t i = 0; i < n; i++) PUT((unsigned char)text[i], 8);
  bit = (bit + 4 + 7) / 8;
  for (int pad = 0xEC; bit < data; bit++, pad ^= 0xEC ^ 0x11) b[bit] = pad;

  // Reed-Solomon error correction
  unsigned char gen[26] = {0}, *rem = b + data, root = 1;
  gen[ec - 1] = 1;
  for (int i = 0; i < ec; i++, root = mul(root, 2))
    for (int j = 0; j < ec; j++) {
      gen[j] = mul(gen[j], root);
      if (j + 1 < ec) gen[j] ^= gen[j + 1];
    }
  for (int i = 0; i < data; i++) {
    unsigned char f = b[i] ^ rem[0];
    memmove(rem, rem + 1, ec - 1);
    rem[ec - 1] = 0;
    for (int j = 0; j < ec; j++) rem[j] ^= mul(gen[j], f);
  }

  // fixed patterns. fn marks modules that carry no data
  unsigned char fn[37 * 37] = {0};
  memset(m, 0, 37 * 37);
#define SET(x, y, d) (m[(y) * side + (x)] = (d), fn[(y) * side + (x)] = 1)
  for (int i = 0; i < side; i++) { SET(6, i, !(i & 1)); SET(i, 6, !(i & 1)); }
  int c[3][2] = {{3, 3}, {side - 4, 3}, {3, side - 4}};
  for (int k = 0; k < 3; k++)
    for (int dy = -4; dy <= 4; dy++)
      for (int dx = -4; dx <= 4; dx++) {
        int x = c[k][0] + dx, y = c[k][1] + dy, ax = dx < 0 ? -dx : dx, ay = dy < 0 ? -dy : dy, r = ax > ay ? ax : ay;
        if (x >= 0 && y >= 0 && x < side && y < side) SET(x, y, r != 2 && r != 4);
      }
  if (v)
    for (int dy = -2; dy <= 2; dy++)
      for (int dx = -2; dx <= 2; dx++) SET(side - 7 + dx, side - 7 + dy, dx == 2 || dx == -2 || dy == 2 || dy == -2 || (!dx && !dy));
  int f = 1 << 3, r = f; // level L, mask 0
  for (int i = 0; i < 10; i++) r = (r << 1) ^ ((r >> 9) * 0x537);
  f = (f << 10 | r) ^ 0x5412;
#define F(i) ((f >> (i)) & 1)
  for (int i = 0; i < 6; i++) SET(8, i, F(i));
  SET(8, 7, F(6)); SET(8, 8, F(7)); SET(7, 8, F(8));
  for (int i = 9; i < 15; i++) SET(14 - i, 8, F(i));
  for (int i = 0; i < 8; i++) SET(side - 1 - i, 8, F(i));
  for (int i = 8; i < 15; i++) SET(8, side - 15 + i, F(i));
  SET(8, side - 8, 1);

  // data in a zigzag from the bottom right, with mask 0
  int i = 0;
  for (int right = side - 1; right >= 1; right -= 2) {
    if (right == 6) right = 5;
    for (int k = 0; k < side; k++)
      for (int j = 0; j < 2; j++) {
        int x = right - j, y = ((right + 1) & 2) ? k : side - 1 - k;
        if (fn[y * side + x]) continue;
        int on = i < (data + ec) * 8 ? (b[i >> 3] >> (7 - (i & 7))) & 1 : 0;
        i++;
        m[y * side + x] = on ^ !((x + y) & 1);
      }
  }
  return side;
}
