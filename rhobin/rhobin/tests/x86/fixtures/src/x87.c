// Arithmetic on long double, which uses the x87 stack.
#include <stdint.h>

long double poly(long double x, const long double *c, int n) {
  long double r = 0;
  for (int i = n - 1; i >= 0; i--)
    r = r * x + c[i];
  return r;
}

long double mix(long double a, double b, float c, int d, long long e) {
  return (a - b) / (c + d) * e - (a > b ? a : -b);
}

int64_t to_int(long double x) {
  return (int64_t)x;
}

uint64_t to_uint(long double x) {
  return (uint64_t)x;
}

long double from_uint(uint64_t x) {
  return x;
}

int compare(long double a, long double b) {
  return (a < b) + (a == b) * 2 + (a != a) * 4;
}

long double magnitudes(long double a, long double b) {
  return __builtin_fabsl(a) + __builtin_sqrtl(b) - __builtin_fmaxl(a, b);
}

double narrow(long double a, float *f) {
  *f = (float)a;
  return (double)(a / 7.0L);
}

long double sum(const long double *a, int n) {
  long double s = 0;
  for (int i = 0; i < n; i++)
    s += a[i];
  return s;
}

void store(long double *out, short s, int i, long double x) {
  out[0] = s;
  out[1] = x * i;
  out[2] = 1.0L;
  out[3] = 0.0L;
  out[4] = -x;
}
