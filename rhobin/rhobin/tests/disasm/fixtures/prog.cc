// C++ code for the disasm fixtures: mangled names in namespaces, classes
// with virtual functions, templates, inline functions (in COMDAT groups),
// static initialization, and exceptions. It's freestanding, so it needs no
// headers.

extern "C" int ext_fn(int);

namespace shapes {

struct Shape {
  virtual ~Shape() {}
  virtual double area() const = 0;
  virtual const char *name() const { return "shape"; }
};

struct Square : Shape {
  double side;
  explicit Square(double s) : side(s) {}
  double area() const override { return side * side; }
  const char *name() const override { return "square"; }
};

struct Circle : Shape {
  double r;
  explicit Circle(double r) : r(r) {}
  double area() const override { return 3.14159265 * r * r; }
};

double total_area(const Shape *const *shapes, int n) {
  double t = 0;
  for (int i = 0; i < n; i++)
    t += shapes[i]->area();
  return t;
}

} // namespace shapes

template <typename T>
struct Accumulator {
  T total;
  Accumulator() : total() {}
  void add(T x) { total += x; }
  T get() const { return total; }
};

template <typename T>
T accumulate(const T *xs, int n) {
  Accumulator<T> acc;
  for (int i = 0; i < n; i++)
    acc.add(xs[i]);
  return acc.get();
}

int accumulate_ints(const int *xs, int n) { return accumulate(xs, n); }
long accumulate_longs(const long *xs, int n) { return accumulate(xs, n); }
double accumulate_doubles(const double *xs, int n) { return accumulate(xs, n); }

struct Counter {
  int count;
  Counter() : count(ext_fn(0)) {}
};

Counter global_counter;

static shapes::Square unit_square(1.0);

const shapes::Shape *make_shape(int kind) {
  static shapes::Circle unit_circle(1.0);
  switch (kind) {
  case 0: return &unit_square;
  case 1: return &unit_circle;
  default: return nullptr;
  }
}

int checked(int x) {
  if (x < 0)
    throw x;
  return ext_fn(x);
}

int guarded(int x) {
  try {
    return checked(x);
  } catch (int e) {
    return -e;
  }
}

int apply_twice(int x) {
  auto f = [](int y) { return ext_fn(y) + 1; };
  return f(f(x));
}

namespace shapes {
int operator+(const Shape &a, const Shape &b) {
  return (int)(a.area() + b.area());
}
}
