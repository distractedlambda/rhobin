// Declared directly, since the fixtures are built without an Apple SDK.
int printf(const char *, ...);

static int counter;
int common_var;
__thread int tls_var = 3;
const char *msg = "hello";
int bss_arr[100];
extern int ext_var;

int answer(int x) { return x + 42 + counter++ + ext_var; }

int main(void) {
  printf("%s %d\n", msg, answer(0));
  return 0;
}
