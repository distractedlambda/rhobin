// C code for the disasm fixtures: calls to external functions, defined and
// external globals, string and floating-point constants, switches with jump
// tables, thread-local variables, function pointers, and weak definitions.
// It's freestanding, so it needs no headers.

extern int ext_fn(int);
extern void ext_log(const char *, ...);
extern int ext_var;
extern __thread int ext_tls;
extern __thread int ext_tls_ie __attribute__((tls_model("initial-exec")));

int counter = 1;
static int hidden_counter;
__thread int tls_var = 7;
static __thread int tls_local;
const char *greeting = "hello";
static int table[16] = {1, 2, 3, 5, 8, 13};
int (*fptr)(int) = ext_fn;
long big_array[1000];
int *counter_addr = &counter;
const char *const names[] = {"zero", "one", "two"};

__attribute__((noinline)) static int helper(int x) {
  return x * 7 + ext_var;
}

int classify(int x) {
  switch (x) {
  case 0: return helper(x);
  case 1: return ext_fn(x + 1);
  case 2: return x * 3;
  case 3: return counter;
  case 4: return ext_var + 2;
  case 5: return table[x];
  case 6: return helper(x - 1) + 9;
  case 7: return -x;
  case 8: return ext_fn(x) * 5;
  case 9: return counter + ext_var;
  case 10: return helper(ext_var);
  case 11: return table[x & 3] - 1;
  case 12: return ext_fn(counter);
  case 13: return x ^ 0x55;
  default: return 0;
  }
}

const char *name_of(int x) {
  switch (x) {
  case 0: return "zero";
  case 1: return "one";
  case 2: return greeting;
  default: return x < 0 ? "negative" : names[x % 3];
  }
}

int use_globals(int i) {
  return table[i & 15] + counter + hidden_counter++ + ext_var;
}

int use_tls(void) {
  return tls_var++ + tls_local++ + ext_tls + ext_tls_ie;
}

int *tls_address(void) {
  return &tls_var;
}

long sum(const long *p, int n) {
  long s = 0;
  for (int i = 0; i < n; i++)
    s += p[i] * (i + 1);
  return s;
}

long sum_big(void) {
  return sum(big_array, 1000);
}

int call_ext(int x) {
  ext_log("value %d: %s\n", x, greeting);
  return ext_fn(x) + fptr(x);
}

double scale(double x) {
  return x * 3.14159 + 2.5;
}

float scalef(float x, float y) {
  return x * 1.75f - y / 3.0f;
}

__attribute__((weak)) int weak_fn(void) {
  return 3;
}

int call_weak(void) {
  return weak_fn() + (fptr == ext_fn);
}
