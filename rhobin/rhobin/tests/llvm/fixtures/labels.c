// Labels as values (GNU C's `&&label`, and computed gotos), which become
// blockaddress constants and indirectbr instructions, and `asm goto`, which
// becomes callbr.

// An interpreter that dispatches through a table of labels in a static
// array: the array's initializer refers to blocks of a function whose body
// comes later in the file.
int run(const unsigned char *code, int acc) {
  static const void *const table[] = {&&inc, &&dbl, &&neg, &&halt};
  goto *table[*code++];
inc:
  acc++;
  goto *table[*code++];
dbl:
  acc *= 2;
  goto *table[*code++];
neg:
  acc = -acc;
  goto *table[*code++];
halt:
  return acc;
}

// Labels' addresses as instructions' operands.
void *volatile last;

int jump(int x) {
  last = x ? &&odd : &&even;
  goto *last;
even:
  return 0;
odd:
  return 1;
}

// asm goto, with outputs and several labels.
int check_bit(unsigned long word, int bit) {
  int out = 0;
  __asm__ goto("tbnz %x1, %2, %l[set]\n\tmov %w0, #1\n\tcbz %x1, %l[zero]"
               : "=r"(out)
               : "r"(word), "i"(3)
               :
               : set, zero);
  return out;
set:
  return -1;
zero:
  return -2;
}
