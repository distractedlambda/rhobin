// Advanced SIMD intrinsics for the instructions that compilers rarely
// generate on their own: cryptography, polynomial multiplication, dot
// products, FP16, complex arithmetic, table lookups, and lane operations.

#include <arm_neon.h>

uint8x16_t aes_round(uint8x16_t s, uint8x16_t k) {
  return vaesmcq_u8(vaeseq_u8(s, k));
}
uint8x16_t aes_inv_round(uint8x16_t s, uint8x16_t k) {
  return vaesimcq_u8(vaesdq_u8(s, k));
}
uint32x4_t sha1(uint32x4_t abcd, uint32_t e, uint32x4_t w0, uint32x4_t w1, uint32x4_t w2) {
  uint32x4_t x = vsha1cq_u32(abcd, e, w0);
  x = vsha1pq_u32(x, vsha1h_u32(e), w1);
  x = vsha1mq_u32(x, e, vsha1su0q_u32(w0, w1, w2));
  return vsha1su1q_u32(x, w2);
}
uint32x4_t sha256(uint32x4_t a, uint32x4_t b, uint32x4_t w0, uint32x4_t w1) {
  uint32x4_t x = vsha256hq_u32(a, b, w0);
  uint32x4_t y = vsha256h2q_u32(b, a, w1);
  return vsha256su1q_u32(vsha256su0q_u32(w0, w1), x, y);
}
poly128_t clmul(poly64_t a, poly64_t b) {
  return vmull_p64(a, b);
}
poly128_t clmul_high(poly64x2_t a, poly64x2_t b) {
  return vmull_high_p64(a, b);
}
poly16x8_t pmull8(poly8x8_t a, poly8x8_t b) {
  return vmull_p8(a, b);
}
uint8x16_t tbl2(uint8x16x2_t t, uint8x16_t i) {
  return vqtbl2q_u8(t, i);
}
uint8x8_t tbx4(uint8x8_t d, uint8x16x4_t t, uint8x8_t i) {
  return vqtbx4_u8(d, t, i);
}
int32x4_t lanes(int32x4_t a, int32x4_t b, int32_t c) {
  int32x4_t x = vmlaq_laneq_s32(a, b, a, 3);
  x = vsetq_lane_s32(c, x, 2);
  x = vqrdmulhq_laneq_s32(x, b, 1);
  return vextq_s32(x, vdupq_laneq_s32(b, 1), 1);
}
int64_t lane_move(int16x8_t a, int64x2_t b) {
  return vgetq_lane_s16(a, 5) + vgetq_lane_s64(b, 1);
}
uint16x8_t shifts(uint16x8_t a, uint32x4_t b) {
  uint16x8_t x = vsriq_n_u16(a, a, 3);
  x = vsliq_n_u16(x, a, 5);
  x = vrsraq_n_u16(x, a, 2);
  return vqrshrn_high_n_u32(vqshrn_n_u32(b, 4), b, 7);
}
int8x16_t saturating(int8x16_t a, int8x16_t b) {
  return vqnegq_s8(vqabsq_s8(vqsubq_s8(vqaddq_s8(a, b), vrhaddq_s8(a, b))));
}
uint32x4_t estimates(uint32x4_t a, float32x4_t b) {
  float32x4_t r = vrecpsq_f32(b, vrecpeq_f32(b));
  r = vrsqrtsq_f32(r, vrsqrteq_f32(r));
  return vaddq_u32(vrecpeq_u32(a), vcvtnq_u32_f32(r));
}
float32x4_t rounding(float32x4_t a) {
  return vaddq_f32(vrndnq_f32(a), vaddq_f32(vrndmq_f32(a), vrndaq_f32(a)));
}
float64x2_t pairwise(float64x2_t a, float64x2_t b) {
  return vpmaxnmq_f64(vpaddq_f64(a, b), b);
}
float32_t across(float32x4_t a) {
  return vmaxnmvq_f32(a) + vminvq_f32(a);
}
uint64x2_t widen(uint32x4_t a, uint32x4_t b) {
  return vmlal_high_u32(vabdl_u32(vget_low_u32(a), vget_low_u32(b)), a, b);
}
uint32x4_t movi(void) {
  return vorrq_u32(vdupq_n_u32(0xff00), vdupq_n_u32(0x12ffff));
}
float32x4_t fmov(void) {
  return vdupq_n_f32(-1.5f);
}
uint64x2_t movi64(void) {
  return vdupq_n_u64(0xff00ff0000ff00ffull);
}
uint32_t crc(uint32_t c, uint64_t v) {
  return c + vaddvq_u32(vreinterpretq_u32_u64(vdupq_n_u64(v)));
}
float64x2_t fixed(int64x2_t a) {
  return vcvtq_n_f64_s64(a, 12);
}
