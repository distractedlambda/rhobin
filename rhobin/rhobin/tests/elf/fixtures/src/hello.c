#include <stdio.h>

static int counter;
int common_var;
__thread int tls_var = 3;
const char *msg = "hello";
int bss_arr[100];

int answer(int x) { return x + 42 + counter++; }

int main(void) {
  printf("%s %d\n", msg, answer(0));
  return 0;
}
