// SME and SME2 intrinsics: streaming mode, outer products, ZA tiles and
// slices, multi-vector operations, and the lookup-table register.

#include <arm_sme.h>

void outer(svbool_t pn, svbool_t pm, svfloat32_t a, svfloat32_t b) __arm_streaming __arm_inout("za") {
  svmopa_za32_f32_m(0, pn, pm, a, b);
  svmops_za32_f32_m(1, pn, pm, a, b);
}
void outer_int(svbool_t pn, svbool_t pm, svint8_t a, svint8_t b) __arm_streaming __arm_inout("za") {
  svmopa_za32_s8_m(2, pn, pm, a, b);
  svaddha_za32_s32_m(3, pn, pm, svreinterpret_s32_s8(a));
}
svfloat32_t slices(svbool_t pg, svfloat32_t z, uint32_t slice) __arm_streaming __arm_inout("za") {
  svwrite_hor_za32_f32_m(0, slice, pg, z);
  svwrite_ver_za32_f32_m(1, slice + 1, pg, z);
  return svread_hor_za32_f32_m(z, pg, 2, slice + 3);
}
void loads(svbool_t pg, const void *p, uint32_t slice) __arm_streaming __arm_inout("za") {
  svld1_hor_za32(0, slice, pg, p);
  svld1_ver_za64(3, slice, pg, p);
  svst1_hor_za8(0, slice + 2, pg, (void *)p);
  svldr_za(slice, p);
  svstr_za(slice + 4, (void *)p);
}
void zero(void) __arm_streaming __arm_inout("za") {
  svzero_za();
  svzero_mask_za(0x15);
}
void multi(svfloat32x2_t a, svfloat32x2_t b, svfloat32_t c, uint32_t slice) __arm_streaming __arm_inout("za") {
  svmla_za32_f32_vg1x2(slice, a, b);
  svmla_single_za32_f32_vg1x2(slice + 1, a, c);
  svmla_lane_za32_f32_vg1x2(slice + 2, a, c, 3);
  svadd_za32_f32_vg1x2(slice, a);
}
svint16x2_t multi_int(svint16x2_t a, svint16x2_t b) __arm_streaming {
  svint16x2_t x = svmax_s16_x2(a, b);
  x = svadd_single_s16_x2(x, svget2_s16(b, 0));
  return svzip_s16_x2(svclamp_single_s16_x2(x, svget2_s16(a, 1), svget2_s16(b, 1)));
}
svuint8_t lookup(svuint8_t idx) __arm_streaming __arm_in("zt0") {
  return svluti2_lane_zt_u8(0, idx, 3);
}
void lookup_ldr(const void *p) __arm_streaming __arm_out("zt0") {
  svldr_zt(0, p);
}
svfloat32x2_t multi_ld(svcount_t pn, const float *p) __arm_streaming {
  svfloat32x2_t v = svld1_f32_x2(pn, p);
  svst1_f32_x2(pn, (float *)p + 64, v);
  return v;
}
