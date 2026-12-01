// Loops that vectorize (with AVX2 and FMA, or AVX-512), some AVX2, FMA,
// F16C, AES, and GFNI intrinsics, and integer code for BMI1 and BMI2.
#include <immintrin.h>
#include <stdint.h>

void saxpy(float *restrict y, const float *restrict x, float a, int n) {
  for (int i = 0; i < n; i++)
    y[i] = a * x[i] + y[i];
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

void max_bytes(uint8_t *restrict a, const uint8_t *restrict b, int n) {
  for (int i = 0; i < n; i++)
    a[i] = a[i] > b[i] ? a[i] : b[i];
}

int64_t sum_widen(const int16_t *a, int n) {
  int64_t s = 0;
  for (int i = 0; i < n; i++)
    s += a[i];
  return s;
}

void gather(float *restrict out, const float *table, const int32_t *idx, int n) {
  for (int i = 0; i < n; i++)
    out[i] = table[idx[i]];
}

void convert(double *restrict out, const float *in, int n) {
  for (int i = 0; i < n; i++)
    out[i] = in[i] * 2.0;
}

void shifts(uint32_t *restrict a, const uint32_t *restrict b, int n) {
  for (int i = 0; i < n; i++)
    a[i] = (a[i] << (b[i] & 31)) ^ (a[i] >> 3);
}

int count_matches(const int32_t *a, int32_t v, int n) {
  int c = 0;
  for (int i = 0; i < n; i++)
    c += a[i] == v;
  return c;
}

void select_min(float *restrict out, const float *a, const float *b, int n) {
  for (int i = 0; i < n; i++)
    out[i] = a[i] < b[i] ? a[i] : b[i] * 0.5f;
}

__m256 fma_ops(__m256 a, __m256 b, __m256 c) {
  return _mm256_fmsub_ps(_mm256_fnmadd_ps(a, b, c), b, _mm256_permute_ps(a, 0x1b));
}

__m256i int_ops(__m256i a, __m256i b) {
  __m256i t = _mm256_shuffle_epi8(a, b);
  t = _mm256_permute4x64_epi64(t, 0x4e);
  t = _mm256_blend_epi32(t, b, 0x5a);
  return _mm256_maddubs_epi16(t, _mm256_srli_epi32(a, 3));
}

__m128 halves(__m128i h, __m256 f) {
  return _mm_add_ps(_mm_cvtph_ps(h), _mm256_extractf128_ps(f, 1))
    + _mm_castsi128_ps(_mm256_cvtps_ph(f, 0));
}

__m128i crypto(__m128i a, __m128i k) {
  return _mm_gf2p8affine_epi64_epi8(_mm_aesenc_si128(a, k), k, 3);
}

#ifdef __x86_64__
uint64_t bits(uint64_t x, uint64_t y, unsigned n) {
  return _pdep_u64(x, y) ^ _pext_u64(y, x) ^ _bzhi_u64(x, n) ^ (x >> n) ^ (y << (n & 7))
    ^ __builtin_ctzll(x | 1) ^ (x & -x) ^ (x & (x - 1)) ^ (~x & y) ^ _bextr_u64(y, 4, 8);
}

unsigned __int128 wide_mul(uint64_t a, uint64_t b) {
  return (unsigned __int128)a * b;
}
#else
uint32_t bits(uint32_t x, uint32_t y, unsigned n) {
  return _pdep_u32(x, y) ^ _pext_u32(y, x) ^ _bzhi_u32(x, n) ^ (x >> n) ^ (y << (n & 7))
    ^ __builtin_ctz(x | 1) ^ (x & -x) ^ (x & (x - 1)) ^ (~x & y) ^ _bextr_u32(y, 4, 8);
}

uint64_t wide_mul(uint32_t a, uint32_t b) {
  return (uint64_t)a * b;
}
#endif
