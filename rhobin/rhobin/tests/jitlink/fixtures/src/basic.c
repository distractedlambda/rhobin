// The main fixture: an object that defines functions and data of several
// kinds, and refers to a library function (`strlen`), a function defined
// with `Linker.define` (`callback`), and a weak symbol that stays undefined
// (`missing`).

typedef unsigned long size_t;
size_t strlen(const char *);
int callback(int);
int missing(void) __attribute__((weak));

static int counter = 5;
int table[4] = {10, 20, 30, 40};
const char *greeting = "hello"; // not constant, so strlen stays a call
int zeros[64];
int common_value; // common, with -fcommon
__attribute__((weak)) int weak_value = 7;

static int twice(int x) { return 2 * x; }
static int thrice(int x) { return 3 * x; }
int (*const ops[2])(int) = {twice, thrice};
int *const table_end = &table[4];

int bump(int n) {
  counter += n;
  return counter;
}

int *table_address(void) { return table; }

int call_back(int x) { return callback(x) * 2; }

size_t greeting_length(void) { return strlen(greeting); }

int apply(int i, int x) { return ops[i](x); }

int has_missing(void) { return missing != 0; }

int read_weak(void) { return weak_value; }

int set_common(int x) {
  common_value = x;
  return zeros[0] + zeros[63];
}

int table_length(void) { return (int)(table_end - table); }

// Large enough for a jump table.
int classify(int x) {
  switch (x) {
  case 0: return 11;
  case 1: return 22;
  case 2: return 33;
  case 3: return 44;
  case 4: return 55;
  case 5: return 66;
  case 6: return 77;
  default: return -1;
  }
}

// Exercises everything above (assuming `callback` adds 1), returning 0 or
// the number of the first failed check.
int selftest(void) {
  int c = bump(0);
  if (bump(1) != c + 1) return 1;
  if (table_address()[2] != 30) return 2;
  if (call_back(20) != 42) return 3;
  if (greeting_length() != 5) return 4;
  if (apply(0, 5) != 10 || apply(1, 5) != 15) return 5;
  if (has_missing()) return 6;
  if (read_weak() != 7) return 7;
  if (set_common(3) != 0 || common_value != 3) return 8;
  if (table_length() != 4) return 9;
  for (int i = 0; i < 7; i++)
    if (classify(i) != 11 * (i + 1)) return 10;
  if (classify(9) != -1) return 10;
  return 0;
}
