// Global-value extras that clang emits: an ifunc, the ifuncs of function
// multiversioning (with their resolvers), and the attributes that section
// pragmas give global variables.

#pragma clang section bss = "my_bss" data = "my_data" rodata = "my_rodata"
int zeroed;
int counter = 1;
const int limit = 10;
#pragma clang section bss = "" data = "" rodata = ""

static int add_generic(int a, int b) { return a + b; }
static void *resolve_add(void) { return (void *)add_generic; }
int add(int, int) __attribute__((ifunc("resolve_add")));

__attribute__((target_clones("default", "sve2")))
int scale(int x) { return x * limit; }

int use(int x) { return add(scale(x), counter) + zeroed; }
