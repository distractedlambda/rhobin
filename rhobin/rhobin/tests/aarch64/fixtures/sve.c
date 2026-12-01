// SVE and SVE2 intrinsics for instructions that compilers rarely generate on
// their own: predicates and counting, gathers and scatters, first-faulting
// loads, permutes, table lookups, matching, and complex and widening
// arithmetic.

#include <arm_sve.h>

svfloat32_t gather(svbool_t pg, const float *base, svint32_t idx, svuint64_t addrs) {
  svfloat32_t x = svld1_gather_s32index_f32(pg, base, idx);
  svfloat64_t y = svld1_gather_u64base_f64(svptrue_b64(), addrs);
  return svadd_f32_x(pg, x, svcvt_f32_f64_x(svptrue_b64(), y));
}
void scatter(svbool_t pg, int64_t *base, svint64_t off, svint64_t v) {
  svst1_scatter_s64offset_s64(pg, base, off, v);
  svst1_scatter_s64index_s64(pg, base, off, v);
}
svuint8_t firstfault(const uint8_t *p, uint64_t n) {
  svsetffr();
  svbool_t pg = svwhilelt_b8_u64(0, n);
  svuint8_t x = svldff1_u8(pg, p);
  svbool_t ok = svrdffr_z(pg);
  svuint8_t y = svldnf1_u8(ok, p + 64);
  return svadd_u8_z(ok, x, y);
}
uint64_t counts(svbool_t pg, svbool_t pq) {
  return svcntp_b32(pg, pq) + svcntb_pat(SV_VL16) + svcntd() + svcntw_pat(SV_POW2)
    + svqincb_n_u64(7, 3) + svqdech_pat_n_s64(9, SV_MUL3, 2);
}
svbool_t predicates(svbool_t a, svbool_t b, svint32_t x, svint32_t y) {
  svbool_t c = svcmpgt_s32(a, x, y);
  c = svnand_b_z(a, c, b);
  c = svbrka_b_z(a, c);
  c = svpnext_b32(a, c);
  c = svpfirst_b(a, c);
  return svorn_b_z(b, c, svptrue_pat_b16(SV_VL7));
}
svint16_t permutes(svint16_t a, svint16_t b, svuint16_t i) {
  svint16_t x = svzip1_s16(a, b);
  x = svuzp2_s16(x, a);
  x = svtrn1_s16(x, b);
  x = svrev_s16(x);
  x = svext_s16(x, a, 3);
  x = svtbl_s16(x, i);
  x = svtbl2_s16(svcreate2_s16(x, a), i);
  x = svtbx_s16(x, b, i);
  return svsplice_s16(svptrue_b16(), x, b);
}
svbool_t match(svbool_t pg, svuint8_t a, svuint8_t b) {
  return svmatch_u8(pg, a, b);
}
svuint32_t histogram(svbool_t pg, svuint32_t a, svuint32_t b) {
  return svhistcnt_u32_z(pg, a, b);
}
svint32_t widening(svint32_t acc, svint16_t a, svint16_t b, svint8_t c, svint8_t d) {
  acc = svmlalb_s32(acc, a, b);
  acc = svmlslt_lane_s32(acc, a, b, 3);
  acc = svdot_s32(acc, c, d);
  acc = svdot_lane_s32(acc, c, d, 1);
  return svaddwt_s32(acc, a);
}
svfloat32_t complex(svbool_t pg, svfloat32_t acc, svfloat32_t a, svfloat32_t b) {
  acc = svcmla_f32_m(pg, acc, a, b, 90);
  acc = svcmla_lane_f32(acc, a, b, 1, 180);
  return svcadd_f32_m(pg, acc, a, 270);
}
svint32_t complex_int(svint32_t acc, svint32_t a, svint32_t b) {
  return svqrdcmlah_s32(svcmla_s32(acc, a, b, 90), a, b, 270);
}
svuint64_t bits(svbool_t pg, svuint64_t a, svuint64_t b) {
  svuint64_t x = sveor3_u64(a, b, a);
  x = svbcax_u64(x, a, b);
  x = svxar_n_u64(x, b, 13);
  x = svbsl_u64(x, a, b);
  x = svrbit_u64_m(x, pg, a);
  return svcnt_u64_x(pg, x);
}
svfloat64_t fp(svbool_t pg, svfloat64_t a, svfloat64_t b, svfloat64_t c) {
  svfloat64_t x = svmla_f64_m(pg, a, b, c);
  x = svmul_n_f64_x(pg, x, 2.0);
  x = svadd_n_f64_m(pg, x, 0.5);
  x = svrecpe_f64(x);
  x = svrsqrts_f64(x, b);
  x = svtsmul_f64(x, svreinterpret_u64_f64(c));
  x = svexpa_f64(svreinterpret_u64_f64(x));
  x = svscale_f64_m(pg, x, svreinterpret_s64_f64(b));
  return svdup_n_f64(svadda_f64(pg, 1.0, x) + svaddv_f64(pg, a) + svmaxnmv_f64(pg, b));
}
svint8_t immediates(svint8_t a) {
  a = svadd_n_s8_x(svptrue_b8(), a, 17);
  a = svand_n_s8_x(svptrue_b8(), a, 0x3c);
  a = svqsub_n_s8(a, 3);
  return svmul_n_s8_x(svptrue_b8(), a, -7);
}
void prefetch(svbool_t pg, const void *p, svuint64_t addrs) {
  svprfb(pg, p, SV_PLDL1KEEP);
  svprfd_vnum(pg, p, 3, SV_PSTL2STRM);
  svprfw_gather_u64base(pg, addrs, SV_PLDL3KEEP);
}
void structures(svbool_t pg, float *p, svfloat32x3_t v) {
  svst3_f32(pg, p, v);
  svfloat32x4_t w = svld4_f32(pg, p + 128);
  svst1_f32(pg, p + 256, svget4_f32(w, 2));
}
svuint32_t index_adr(svuint32_t base, svuint32_t off) {
  return svadd_u32_x(svptrue_b32(), svindex_u32(3, 5), svadrw_u32base_u32index(base, off));
}
