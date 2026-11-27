// A small C++ program for the decoder tests, compiled at -O1 with exceptions
// and without debug info: invoke, landingpad (with cleanup and catch
// clauses), resume, personality functions, and comdats (from inline
// functions and templates). It has no virtual functions, since vtables use
// GEP constants with inrange, which the decoder doesn't support.
#include <stdexcept>

struct Square {
  double side;
  explicit Square(double s) : side(s) {}
  ~Square();
  double area() const { return side * side; }
};

double measure(const Square &s);

double checked_area(const Square &s) {
  double a = measure(s);
  if (a < 0)
    throw std::runtime_error("negative area");
  return a;
}

template <typename T> __attribute__((noinline)) T twice(T v) { return v + v; }

int safe(int n) {
  try {
    Square sq(n);
    return twice(static_cast<int>(checked_area(sq)));
  } catch (const std::runtime_error &) {
    return -1;
  } catch (...) {
    return -2;
  }
}
