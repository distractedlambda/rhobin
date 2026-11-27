// The other half of mutual_a.c.

int is_even(unsigned);
extern int a_value;
int b_value = 4;
long long shared_common[2]; // common, with -fcommon

int is_odd(unsigned n) { return n == 0 ? 0 : is_even(n - 1); }

int read_a(void) { return a_value; }

int chosen(void) { return 2; }

__attribute__((weak)) int first_weak(void) { return 2; }

int call_first_weak(void) { return first_weak(); }

int get_shared(void) { return (int)shared_common[0]; }
