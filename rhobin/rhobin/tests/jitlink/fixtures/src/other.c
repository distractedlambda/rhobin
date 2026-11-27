// An object that refers to definitions in basic.c, and defines its own copy
// of the weak `weak_value`, which gives way to the one already defined.

extern int table[4];
int bump(int);
__attribute__((weak)) int weak_value = 8;

int other_sum(void) { return table[0] + table[3]; }

int other_bump(int n) { return bump(n); }

int *other_table(void) { return table; }

int other_weak(void) { return weak_value; }
