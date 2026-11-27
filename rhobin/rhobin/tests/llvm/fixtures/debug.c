/* Compiled with -g at -O0 (debug-O0.bc: dbg_declare records) and at -O2
   (debug.bc: dbg_value and dbg_assign records, DIArgLists, and inlined
   locations). */
struct point {
  int x, y;
};

static int square(int v) {
  return v * v;
}

int norm2(struct point p) {
  return square(p.x) + square(p.y);
}

int sum(const int *xs, int n) {
  int total = 0;
  for (int i = 0; i < n; i++)
    total += xs[i];
  return total;
}

int fill(int n) {
  int buf[8];
  for (int i = 0; i < 8; i++)
    buf[i] = i * n;
  return sum(buf, 8);
}

long scaled(long a, long b) {
  long d = a - b;
  return d * 3;
}

int dead(int a, int b) {
  int unused = a * b + a;
  (void)unused;
  return a;
}

void escape(int *);

int partial(int a) {
  int local[2];
  local[0] = a;
  local[1] = a + 1;
  escape(local);
  return local[0];
}
