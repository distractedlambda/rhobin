// With mutual_b.c, a pair of objects that refer to each other, and so can
// be linked only as a batch. Between them they exercise resolution within a
// batch: mutually-recursive functions, data in the other object, a weak
// definition that gives way to the other object's non-weak one, two weak
// definitions (of which the first wins), and common symbols of different
// sizes, which are merged.
//
// Nothing here takes an address, so that the copies compiled without PIC
// use only PC-relative references (which reach anywhere in a batch).

int is_odd(unsigned);
extern int b_value;
int a_value = 3;
int shared_common; // common, with -fcommon; mutual_b.c's is larger

int is_even(unsigned n) { return n == 0 ? 1 : is_odd(n - 1); }

int read_b(void) { return b_value; }

__attribute__((weak)) int chosen(void) { return 1; }

int call_chosen(void) { return chosen(); }

__attribute__((weak)) int first_weak(void) { return 1; }

void set_shared(int x) { shared_common = x; }
