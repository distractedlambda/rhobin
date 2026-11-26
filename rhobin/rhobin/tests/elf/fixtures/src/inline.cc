// The static local in an inline function lands in a COMDAT section group.
inline int f(int x) {
  static int s;
  return x + s++;
}

int g() { return f(3); }
