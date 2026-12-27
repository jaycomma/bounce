// Draws text as a QR code (byte mode, error correction L, versions 1 to 5).
// m holds side*side modules, 1 is dark. Returns the side length, or 0 if the text is too long (over 106 bytes).
int QRMake(const char *text, unsigned char m[37 * 37]);
