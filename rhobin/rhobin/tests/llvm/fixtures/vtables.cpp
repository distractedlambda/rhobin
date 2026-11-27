// Classes with virtual functions, whose vtables optimized code refers to
// with GEP constant expressions that have inrange.
struct Shape {
  virtual ~Shape();
  virtual int area() const = 0;
  virtual int sides() const { return 0; }
};

struct Rect : Shape {
  int w, h;
  Rect(int w, int h) : w(w), h(h) {}
  int area() const override { return w * h; }
  int sides() const override { return 4; }
};

struct Square : Rect {
  explicit Square(int s) : Rect(s, s) {}
  int area() const override { return w * w; }
};

// Multiple inheritance, for a vtable group with several vtables.
struct Named {
  virtual const char *name() const { return "named"; }
};

struct Tile : Square, Named {
  explicit Tile(int s) : Square(s) {}
  const char *name() const override { return "tile"; }
};

Shape::~Shape() {}

Shape *make(int kind, int n) {
  switch (kind) {
  case 0:
    return new Rect(n, n + 1);
  case 1:
    return new Square(n);
  default:
    return new Tile(n);
  }
}

int total(Shape *s) { return s->area() + s->sides(); }
