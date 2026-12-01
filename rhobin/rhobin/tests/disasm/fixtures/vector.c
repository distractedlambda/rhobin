// C code for the vector fixtures of the disasm tests: loops that a compiler
// vectorizes (for x86, with AVX2 or AVX-512), over global arrays and
// arrays that are passed in, with constants from the constant pool,
// gathers, masked tails, reductions, and calls to an external function;
// and arithmetic on vector types with constants broadcast from memory.
// It's freestanding, so it needs no headers.

extern float ext_scale(float);
extern int ext_data[];

float weights[1024];
int counts[1024];
static double samples[512];
static const int lookup[64] = {3, 1, 4, 1, 5, 9, 2, 6, 5, 3, 5, 8, 9, 7, 9, 3};

void scale(float *restrict out, const float *restrict in, int n) {
  for (int i = 0; i < n; i++)
    out[i] = in[i] * weights[i] + 1.5f;
}

int sum_counts(int n) {
  int s = 0;
  for (int i = 0; i < n; i++)
    s += counts[i] * 3 + ext_data[i];
  return s;
}

void gather(int *restrict out, const int *restrict idx, int n) {
  for (int i = 0; i < n; i++)
    out[i] = lookup[idx[i] & 63] + counts[idx[i] & 1023];
}

double dot(int n) {
  double s = 0;
  for (int i = 0; i < n; i++)
    s += samples[i] * samples[n - i];
  return s;
}

void clamp(float *data, int n, float lo, float hi) {
  for (int i = 0; i < n; i++) {
    float v = data[i];
    data[i] = v < lo ? lo : v > hi ? hi : v;
  }
}

void fill(double v) {
  for (int i = 0; i < 512; i++)
    samples[i] = v * i;
}

float rescale(float x) {
  for (int i = 0; i < 1024; i++)
    weights[i] = weights[i] * x + (float)counts[i];
  return ext_scale(weights[7]);
}

void convert(short *restrict out, const float *restrict in, int n) {
  for (int i = 0; i < n; i++)
    out[i] = (short)(in[i] * 256.0f);
}

// Vector types, whose constant operands are broadcast from memory (with
// AVX-512, which passes them in registers).
#ifdef __AVX512F__
typedef int v16si __attribute__((vector_size(64)));
typedef double v8df __attribute__((vector_size(64)));

v16si mask_add(v16si x) {
  return (x + 7) & 1023;
}

v8df affine(v8df x) {
  return x * 0.25 + 3.0;
}
#endif
