// General-purpose integer code: arithmetic of every width, bit operations,
// branches, switches, calls, atomics, and string operations.
#include <stdint.h>
#include <string.h>

extern int external(int, long);
extern char buffer[256];
static int counter;

int64_t arith(int64_t a, int32_t b, int16_t c, int8_t d, uint64_t e) {
  int64_t r = a * b + c / (d | 1) - (int64_t)(e % 7);
  r ^= (r << 13) | ((uint64_t)r >> 7);
  r += __builtin_popcountll(e) + __builtin_ctzll(e | 1) + __builtin_clzll(e | 1);
#ifdef __SIZEOF_INT128__
  r -= (int64_t)((__int128)a * e >> 64);
#endif
  return r + __builtin_bswap64((uint64_t)a) + __builtin_bswap32((uint32_t)b);
}

int narrow(uint8_t a, uint16_t b, int8_t c, int16_t d) {
  return (a + b) * (c - d) + (b >> (a & 7)) + (int)(uint8_t)(a * c);
}

int branchy(int x, int y) {
  if (x < y)
    return x > 0 ? external(x, y) : -x;
  if ((unsigned)x > (unsigned)y)
    return y;
  return x == y ? 1 : x & y;
}

int dispatch(int op, int a, int b) {
  switch (op) {
  case 0: return a + b;
  case 1: return a - b;
  case 2: return a * b;
  case 3: return b ? a / b : 0;
  case 4: return a << (b & 31);
  case 5: return a >> (b & 31);
  case 6: return a ^ b;
  case 7: return ~a;
  default: return -1;
  }
}

int atomics(int *p, long *q) {
  __atomic_fetch_add(p, 5, __ATOMIC_SEQ_CST);
  int expected = 3;
  __atomic_compare_exchange_n(p, &expected, 4, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST);
  __atomic_fetch_or(q, 0x100, __ATOMIC_RELAXED);
  long old = __atomic_exchange_n(q, 9, __ATOMIC_ACQ_REL);
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
  return expected + (int)old + __atomic_add_fetch(&counter, 1, __ATOMIC_SEQ_CST);
}

void strings(char *dst, const char *src, size_t n) {
  memcpy(dst, src, n);
  memset(buffer, 0, sizeof buffer);
  dst[n] = (char)strlen(src);
  __builtin_memmove(dst + 1, dst, 64);
}

int bits(uint32_t x, uint64_t y, int k) {
  int r = (x >> k) & 1;
  r += (y & (1ull << (k & 63))) != 0;
  y |= 1ull << (k & 63);
  return r + (int)(y >> 3) + __builtin_parity(x) + (int)__builtin_rotateleft32(x, k);
}

long frame(int n) {
  volatile char local[n];
  local[0] = 1;
  return (long)local[n - 1] + (long)__builtin_frame_address(0);
}
