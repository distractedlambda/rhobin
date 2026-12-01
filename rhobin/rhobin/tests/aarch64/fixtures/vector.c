// Loops that clang vectorizes with Advanced SIMD (or SVE): arithmetic,
// comparisons and selection, widening and narrowing, saturation,
// conversions, reductions, and shuffles, in several element types.

#include <stdint.h>
#include <stddef.h>

#define LOOP(name, type, expr)                                          \
  void name(type *restrict d, const type *restrict a, const type *restrict b, size_t n) { \
    for (size_t i = 0; i < n; i++) d[i] = (expr);                     \
  }

#define ARITH(t)                                        \
  LOOP(add_##t, t, a[i] + b[i])                         \
  LOOP(sub_##t, t, a[i] - b[i])                         \
  LOOP(mul_##t, t, a[i] * b[i])                         \
  LOOP(min_##t, t, a[i] < b[i] ? a[i] : b[i])           \
  LOOP(max_##t, t, a[i] > b[i] ? a[i] : b[i])           \
  LOOP(and_##t, t, a[i] & b[i])                         \
  LOOP(bic_##t, t, a[i] & ~b[i])                        \
  LOOP(or_##t, t, a[i] | b[i])                          \
  LOOP(xor_##t, t, a[i] ^ b[i])                         \
  LOOP(shl_##t, t, a[i] << 3)                           \
  LOOP(shr_##t, t, a[i] >> 2)                           \
  LOOP(vshl_##t, t, a[i] << (b[i] & 7))                 \
  LOOP(sel_##t, t, a[i] == b[i] ? a[i] : (t)7)          \
  LOOP(mla_##t, t, d[i] + a[i] * b[i])                  \
  LOOP(abd_##t, t, a[i] > b[i] ? a[i] - b[i] : b[i] - a[i]) \
  LOOP(avg_##t, t, (a[i] + b[i] + 1) >> 1)              \
  t sum_##t(const t *a, size_t n) {                     \
    t s = 0;                                            \
    for (size_t i = 0; i < n; i++) s += a[i];           \
    return s;                                           \
  }                                                     \
  t vmax_##t(const t *a, size_t n) {                    \
    t s = a[0];                                         \
    for (size_t i = 0; i < n; i++) s = a[i] > s ? a[i] : s; \
    return s;                                           \
  }

ARITH(int8_t)
ARITH(uint8_t)
ARITH(int16_t)
ARITH(uint16_t)
ARITH(int32_t)
ARITH(uint32_t)
ARITH(int64_t)
ARITH(uint64_t)

#define FARITH(t)                                       \
  LOOP(fadd_##t, t, a[i] + b[i])                        \
  LOOP(fmul_##t, t, a[i] * b[i])                        \
  LOOP(fdiv_##t, t, a[i] / b[i])                        \
  LOOP(fma_##t, t, d[i] + a[i] * b[i])                  \
  LOOP(fmin_##t, t, a[i] < b[i] ? a[i] : b[i])          \
  LOOP(fabs_##t, t, a[i] < 0 ? -a[i] : a[i])            \
  LOOP(fneg_##t, t, -a[i] * (t)2.5)                     \
  LOOP(fsel_##t, t, a[i] >= (t)0 ? a[i] : b[i])         \
  LOOP(fsqrt_##t, t, __builtin_sqrt(a[i]))              \
  t fsum_##t(const t *a, size_t n) {                    \
    t s = 0;                                            \
    for (size_t i = 0; i < n; i++) s += a[i];           \
    return s;                                           \
  }                                                     \
  t fdot_##t(const t *a, const t *b, size_t n) {        \
    t s = 0;                                            \
    for (size_t i = 0; i < n; i++) s = __builtin_fma(a[i], b[i], s); \
    return s;                                           \
  }

FARITH(float)
FARITH(double)

// Widening, narrowing, and conversions.
void widen8(int32_t *restrict d, const int8_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[i];
}
void widen16u(uint64_t *restrict d, const uint16_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[i];
}
void narrow32(int8_t *restrict d, const int32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (int8_t)a[i];
}
void widen_mul(int32_t *restrict d, const int16_t *restrict a, const int16_t *restrict b, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (int32_t)a[i] * b[i];
}
void sat_add(uint8_t *restrict d, const uint8_t *restrict a, const uint8_t *restrict b, size_t n) {
  for (size_t i = 0; i < n; i++) {
    unsigned s = a[i] + b[i];
    d[i] = s > 255 ? 255 : s;
  }
}
void clamp16(int16_t *restrict d, const int32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) {
    int32_t v = a[i];
    d[i] = v > 32767 ? 32767 : v < -32768 ? -32768 : v;
  }
}
void i2f(float *restrict d, const int32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (float)a[i];
}
void f2u(uint32_t *restrict d, const float *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (uint32_t)a[i];
}
void f2d(double *restrict d, const float *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[i];
}
void d2f(float *restrict d, const double *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (float)a[i];
}
void fixed(int32_t *restrict d, const float *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = (int32_t)(a[i] * 65536.0f);
}
int64_t sad(const uint8_t *a, const uint8_t *b, size_t n) {
  int64_t s = 0;
  for (size_t i = 0; i < n; i++) s += a[i] > b[i] ? a[i] - b[i] : b[i] - a[i];
  return s;
}
int32_t dot8(const int8_t *a, const int8_t *b, size_t n) {
  int32_t s = 0;
  for (size_t i = 0; i < n; i++) s += a[i] * b[i];
  return s;
}
uint32_t popcount(const uint64_t *a, size_t n) {
  uint32_t s = 0;
  for (size_t i = 0; i < n; i++) s += __builtin_popcountll(a[i]);
  return s;
}

// Shuffles: interleaving, reversal, and gathers through a table.
void interleave(int16_t *restrict d, const int16_t *restrict a, const int16_t *restrict b, size_t n) {
  for (size_t i = 0; i < n; i++) {
    d[2 * i] = a[i];
    d[2 * i + 1] = b[i];
  }
}
void deinterleave3(float *restrict x, float *restrict y, float *restrict z, const float *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) {
    x[i] = a[3 * i];
    y[i] = a[3 * i + 1];
    z[i] = a[3 * i + 2];
  }
}
void reverse(uint32_t *restrict d, const uint32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[n - 1 - i];
}
void bswap(uint32_t *restrict d, const uint32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = __builtin_bswap32(a[i]);
}
void gather(float *restrict d, const float *restrict a, const int32_t *restrict idx, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[idx[i]];
}
void splat(double *d, double v, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = v;
}
void scale(float *restrict d, const float *restrict a, float k, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = a[i] * k + 1.0f;
}
void cond_store(int32_t *restrict d, const int32_t *restrict a, size_t n) {
  for (size_t i = 0; i < n; i++)
    if (a[i] > 0) d[i] = a[i] * 3;
}
