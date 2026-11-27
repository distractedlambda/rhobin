/* A small C program for the decoder tests, compiled at -O2 without debug
   info: loops (with loop metadata), type-based alias analysis metadata,
   switch tables, varargs, structs, and range/initializes attributes. */
#include <stdarg.h>
#include <stddef.h>

struct point {
  int x, y;
  double weight;
};

static const char *const names[] = {"zero", "one", "two", "three"};

int sum(const int *values, size_t n) {
  int total = 0;
  for (size_t i = 0; i < n; i++)
    total += values[i];
  return total;
}

void scale(struct point *points, int n, double factor) {
  for (int i = 0; i < n; i++) {
    points[i].x *= 2;
    points[i].weight *= factor;
  }
}

const char *name(unsigned i) {
  return i < 4 ? names[i] : "many";
}

int classify(int c) {
  switch (c) {
  case 'a': return 1;
  case 'e': return 2;
  case 'i': return 3;
  case 'o': return 4;
  case 'u': return 5;
  default: return 0;
  }
}

int total(int count, ...) {
  va_list ap;
  va_start(ap, count);
  int t = 0;
  for (int i = 0; i < count; i++)
    t += va_arg(ap, int);
  va_end(ap);
  return t;
}

void init(struct point *p) {
  p->x = 0;
  p->y = 0;
}

unsigned char low_byte(unsigned v) {
  return v & 0xff;
}
