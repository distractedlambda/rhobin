// Advanced SIMD intrinsics of Armv8.2-A and later: dot products, FP16,
// complex arithmetic, BF16, matrix multiplication, and SHA-3/SHA-512/SM3/SM4.

#include <arm_neon.h>

uint32x4_t udot(uint32x4_t acc, uint8x16_t a, uint8x16_t b) {
  return vdotq_laneq_u32(vdotq_u32(acc, a, b), a, b, 3);
}
int32x2_t sdot(int32x2_t acc, int8x8_t a, int8x8_t b) {
  return vdot_lane_s32(vdot_s32(acc, a, b), a, b, 1);
}
float16x8_t fp16(float16x8_t a, float16x8_t b, float16x4_t c) {
  float16x8_t x = vfmaq_f16(a, b, a);
  x = vfmaq_lane_f16(x, a, c, 2);
  x = vdivq_f16(x, vabsq_f16(b));
  return vrndnq_f16(vsqrtq_f16(vmulxq_laneq_f16(x, b, 7)));
}
float16_t fp16_across(float16x8_t a) {
  return vmaxvq_f16(a) + vminnmvq_f16(a);
}
float32x4_t fmlal(float32x4_t acc, float16x8_t a, float16x8_t b) {
  return vfmlalq_high_f16(vfmlslq_low_f16(acc, a, b), a, b);
}
float32x4_t complex(float32x4_t acc, float32x4_t a, float32x4_t b) {
  float32x4_t x = vcmlaq_rot90_f32(vcmlaq_f32(acc, a, b), a, b);
  x = vcmlaq_laneq_f32(x, a, b, 1);
  return vcaddq_rot270_f32(x, a);
}
float16x8_t complex16(float16x8_t acc, float16x8_t a, float16x4_t b) {
  return vcmlaq_rot180_lane_f16(vcaddq_rot90_f16(acc, a), a, b, 1);
}
int16x8_t rdm(int16x8_t a, int16x8_t b, int16x8_t c) {
  return vqrdmlshq_laneq_s16(vqrdmlahq_s16(a, b, c), b, c, 5);
}
int32x4_t matmul(int32x4_t acc, int8x16_t a, int8x16_t b, uint8x16_t c) {
  return vusdotq_laneq_s32(vusmmlaq_s32(vmmlaq_s32(acc, a, b), c, a), c, a, 2);
}
float32x4_t bf16(float32x4_t acc, bfloat16x8_t a, bfloat16x8_t b) {
  float32x4_t x = vbfdotq_laneq_f32(vbfdotq_f32(acc, a, b), a, b, 2);
  x = vbfmlalbq_f32(vbfmmlaq_f32(x, a, b), a, b);
  return vbfmlaltq_laneq_f32(x, a, b, 7);
}
bfloat16x8_t bfcvt(float32x4_t a, float32x4_t b) {
  return vcvtq_high_bf16_f32(vcvtq_low_bf16_f32(a), b);
}
uint64x2_t sha3(uint64x2_t a, uint64x2_t b, uint64x2_t c) {
  uint64x2_t x = veor3q_u64(a, b, c);
  x = vbcaxq_u64(x, a, b);
  x = vrax1q_u64(x, c);
  return vxarq_u64(x, a, 17);
}
uint64x2_t sha512(uint64x2_t a, uint64x2_t b, uint64x2_t c) {
  uint64x2_t x = vsha512hq_u64(a, b, c);
  x = vsha512h2q_u64(x, b, c);
  return vsha512su1q_u64(vsha512su0q_u64(x, a), b, c);
}
uint32x4_t sm3(uint32x4_t a, uint32x4_t b, uint32x4_t c) {
  uint32x4_t x = vsm3ss1q_u32(a, b, c);
  x = vsm3tt1aq_u32(x, a, b, 1);
  x = vsm3tt2bq_u32(x, a, b, 3);
  x = vsm3partw1q_u32(x, a, b);
  return vsm3partw2q_u32(x, a, b);
}
uint32x4_t sm4(uint32x4_t a, uint32x4_t b) {
  return vsm4eq_u32(vsm4ekeyq_u32(a, b), b);
}
float32x4_t frint(float32x4_t a) {
  return vrnd32xq_f32(vrnd64zq_f32(a));
}
