// Funclet-based (Windows) exception handling: try/catch with several
// handlers (including a catch-all and a nested try with a rethrow), and
// destructors that run as cleanups.
struct Error {
  int code;
};

void may_throw(int);
void log(int);

struct Guard {
  int id;
  ~Guard() { log(id); }
};

int handle(int x) {
  try {
    Guard g{x};
    may_throw(x);
    return 0;
  } catch (Error &e) {
    return e.code;
  } catch (int n) {
    try {
      may_throw(n);
    } catch (...) {
      throw;
    }
    return n;
  }
}

void cleanups(int x) {
  Guard a{x};
  Guard b{x + 1};
  may_throw(x);
}
