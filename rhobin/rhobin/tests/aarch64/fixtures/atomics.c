// Atomic operations of every size, fences, and compare-and-swap, which
// compile to exclusives (Armv8.0) or to LSE atomics (Armv8.1 and later).

#include <stdatomic.h>
#include <stdint.h>

_Atomic uint8_t a8;
_Atomic uint16_t a16;
_Atomic uint32_t a32;
_Atomic uint64_t a64;
_Atomic __int128 a128;

uint64_t fetch_ops(uint64_t v) {
  uint64_t r = atomic_fetch_add(&a64, v);
  r += atomic_fetch_sub_explicit(&a32, (uint32_t)v, memory_order_relaxed);
  r += atomic_fetch_or_explicit(&a16, (uint16_t)v, memory_order_release);
  r += atomic_fetch_and_explicit(&a8, (uint8_t)v, memory_order_acquire);
  r += atomic_fetch_xor(&a64, r);
  atomic_fetch_add_explicit(&a32, 1, memory_order_relaxed);
  return r;
}

int compare_exchange(uint64_t expected, uint64_t desired) {
  int ok = atomic_compare_exchange_strong(&a64, &expected, desired);
  uint32_t e32 = (uint32_t)expected;
  ok += atomic_compare_exchange_weak_explicit(
    &a32, &e32, (uint32_t)desired, memory_order_acq_rel, memory_order_acquire);
  uint8_t e8 = 1;
  ok += atomic_compare_exchange_strong(&a8, &e8, 2);
  return ok;
}

__int128 wide(__int128 v) {
  __int128 old = atomic_exchange(&a128, v);
  __int128 e = 0;
  atomic_compare_exchange_strong(&a128, &e, old);
  return atomic_load(&a128) + e;
}

uint64_t loads_and_stores(uint64_t v) {
  atomic_store_explicit(&a64, v, memory_order_release);
  atomic_store(&a16, (uint16_t)v);
  uint64_t r = atomic_load_explicit(&a64, memory_order_acquire);
  r += atomic_load_explicit(&a32, memory_order_relaxed);
  r += atomic_exchange_explicit(&a8, 3, memory_order_acq_rel);
  atomic_thread_fence(memory_order_seq_cst);
  atomic_signal_fence(memory_order_seq_cst);
  atomic_thread_fence(memory_order_acquire);
  return r;
}

int min_max(int v) {
  int r = __atomic_fetch_max((int *)&a32, v, __ATOMIC_SEQ_CST);
  r += __atomic_fetch_min((int *)&a32, v, __ATOMIC_RELAXED);
  r += __atomic_fetch_max((unsigned *)&a32, (unsigned)v, __ATOMIC_ACQUIRE);
  return r;
}
