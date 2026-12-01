// General compiler-generated code: integer and floating-point arithmetic,
// bit manipulation, branches and jump tables, loops, calls, globals, and
// thread-local variables.

#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>

extern int external_function(int);
extern int external_array[];
static int counter;
__thread int tls_counter;
int (*callback)(int);

struct point {
  double x, y;
  int tag;
};

int bit_tricks(uint64_t x, uint32_t y) {
  int a = __builtin_popcountll(x) + __builtin_clzll(x | 1) + __builtin_ctz(y | 1);
  uint64_t r = __builtin_bswap64(x) ^ ((x << 13) | (x >> 51));
  return a + (int)(r >> (y & 63)) + (int)((y >> 3) & 0x1ff) + (int)(int8_t)y;
}

int64_t arith(int64_t a, int64_t b, int32_t c, uint32_t d) {
  int64_t q = b ? a / b : 0;
  uint64_t u = d ? (uint64_t)a / d : 1;
  __int128 p = (__int128)a * b;
  return q + (int64_t)u + (int64_t)(p >> 64) + (int64_t)c * d - (a < b ? a : b) + (a % 7);
}

const char *classify(int n) {
  switch (n) {
  case 0: return "zero";
  case 1: return "one";
  case 2: return "two";
  case 3: return "three";
  case 4: return "four";
  case 5: return "five";
  case 7: return "seven";
  default: return "many";
  }
}

int select_ops(int a, int b, int c) {
  int r = a > b ? c : a;
  r += a == b;
  r -= (a < c) ? -1 : 0;
  r ^= (b != c) ? ~a : a + 1;
  return r + (a >= 0 ? a : -a);
}

double fp_ops(double x, float y, int i, long l) {
  double r = __builtin_sqrt(x) * y + (double)i / (x + 1.5);
  float f = (float)x * 0.25f - y;
  r += __builtin_fma(x, r, -2.0) + __builtin_fabs(x - y);
  r += (double)l + (long)(r * 3.0) + (unsigned)(f) + (x < y ? 1.0 : -0.5);
  r += __builtin_floor(x) + __builtin_ceil(y) + __builtin_trunc(r) + __builtin_round(x);
  return r > 100.0 ? r : (double)f;
}

_Float16 half_ops(_Float16 a, _Float16 b) {
  return a * b + (_Float16)1.0;
}

long sum_array(const int *p, size_t n) {
  long s = 0;
  for (size_t i = 0; i < n; i++) {
    s += p[i] * (long)(i + 1);
    if (s > 1000000)
      break;
  }
  return s;
}

int sum_varargs(int n, ...) {
  va_list ap;
  va_start(ap, n);
  int s = 0;
  for (int i = 0; i < n; i++)
    s += va_arg(ap, int);
  va_end(ap);
  return s;
}

int recursive(int n) {
  return n <= 1 ? 1 : n * recursive(n - 1) + external_function(n);
}

int use_globals(int i) {
  counter += i;
  tls_counter += counter;
  return external_array[i & 15] + (callback ? callback(i) : 0) + tls_counter;
}

struct point make_point(double x, double y, int tag) {
  struct point p = {x * 2, y - 1, tag};
  return p;
}

void copy_points(struct point *dst, const struct point *src, int n) {
  for (int i = 0; i < n; i++)
    dst[i] = src[n - 1 - i];
}

__attribute__((target("crc")))
uint32_t crc_step(uint32_t crc, uint8_t byte) {
  return __builtin_arm_crc32b(crc, byte) ^ __builtin_arm_crc32cw(crc, byte);
}
