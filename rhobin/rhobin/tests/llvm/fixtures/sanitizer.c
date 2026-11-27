// Sanitizer metadata on global variables, which clang emits under
// AddressSanitizer for globals that are exempt from it.

__attribute__((no_sanitize("address"))) int exempt[4] = {1, 2, 3, 4};
int checked[4];

int get(int i) { return exempt[i] + checked[i]; }
