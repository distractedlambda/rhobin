// Loops that vectorize with SSE4.2, and SSE4.2 intrinsics.
#include <nmmintrin.h>
#include <stdint.h>

void add_floats(float *restrict a, const float *restrict b, const float *restrict c, int n) {
  for (int i = 0; i < n; i++)
    a[i] = b[i] * c[i] + a[i];
}

double dot(const double *a, const double *b, int n) {
  double sum = 0;
  for (int i = 0; i < n; i++)
    sum += a[i] * b[i];
  return sum;
}

void mul_ints(int32_t *restrict a, const int32_t *restrict b, int n) {
  for (int i = 0; i < n; i++)
    a[i] *= b[i];
}

void clamp_bytes(uint8_t *restrict a, const uint8_t *restrict b, int n) {
  for (int i = 0; i < n; i++)
    a[i] = a[i] > b[i] ? a[i] : b[i];
}

int64_t sum_widen(const int16_t *a, int n) {
  int64_t s = 0;
  for (int i = 0; i < n; i++)
    s += a[i];
  return s;
}

void select_min(int32_t *restrict out, const int32_t *a, const int32_t *b, int n) {
  for (int i = 0; i < n; i++)
    out[i] = a[i] < b[i] ? a[i] : b[i];
}

void floors(float *restrict a, const double *restrict b, int n) {
  for (int i = 0; i < n; i++)
    a[i] = __builtin_floor(b[i]) + __builtin_ceilf(a[i]);
}

void convert(double *restrict d, const int32_t *restrict s, float *restrict f, int n) {
  for (int i = 0; i < n; i++) {
    d[i] = s[i];
    f[i] = (float)d[i] / 3.0f;
  }
}

int eq64(const int64_t *a, const int64_t *b, int n) {
  int count = 0;
  for (int i = 0; i < n; i++)
    count += a[i] > b[i];
  return count;
}

uint32_t crc(const uint8_t *p, int n, uint64_t x) {
  uint32_t c = ~0u;
  for (int i = 0; i < n; i++)
    c = _mm_crc32_u8(c, p[i]);
  c = _mm_crc32_u16(c, (uint16_t)n);
  c = _mm_crc32_u32(c, (uint32_t)x);
  return (uint32_t)_mm_crc32_u64(c, x);
}

int find_any(const char *haystack, const char *set) {
  __m128i h = _mm_loadu_si128((const __m128i *)haystack);
  __m128i s = _mm_loadu_si128((const __m128i *)set);
  return _mm_cmpistri(s, h, _SIDD_UBYTE_OPS | _SIDD_CMP_EQUAL_ANY)
         + _mm_cmpestri(s, 4, h, 16, _SIDD_UBYTE_OPS | _SIDD_CMP_RANGES)
         + _mm_popcnt_u64((uint64_t)haystack[0]);
}

__m128i shuffle(__m128i a, __m128i b, int k) {
  __m128i r = _mm_shuffle_epi8(a, b);
  r = _mm_blend_epi16(r, a, 0x5a);
  r = _mm_insert_epi32(r, k, 2);
  r = _mm_max_epu32(r, _mm_cvtepu8_epi32(b));
  r = _mm_add_epi32(r, _mm_set1_epi32(_mm_extract_epi8(a, 3)));
  return _mm_alignr_epi8(r, _mm_hadd_epi16(r, b), 5);
}

float dp(__m128 a, __m128 b) {
  return _mm_cvtss_f32(_mm_dp_ps(a, b, 0xf1)) + _mm_cvtss_f32(_mm_round_ps(a, _MM_FROUND_TO_ZERO));
}
