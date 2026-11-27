// An object that uses thread-local storage, which isn't supported.

__thread int tls_value;

int get_tls_value(void) { return tls_value; }
