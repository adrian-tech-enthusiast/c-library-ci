/**
 * @file malloc_wrapper.c
 * @brief The malloc() that the linker puts in the place of the real one.
 */
#include <stdbool.h>
#include "malloc_wrapper.h"

/**
 * Call the C library's malloc(), under the name the linker gives it.
 *
 * @param size_t size
 *   The number of bytes to allocate.
 *
 * @return void*
 *   The new block, or NULL when there is no memory left.
 */
void *__real_malloc(size_t size);

/**
 * Whether the next call to malloc() fails.
 */
static bool next_call_fails = false;

/** {@inheritdoc} */
void fail_next_malloc(void) {
  next_call_fails = true;
}

/** {@inheritdoc} */
void *__wrap_malloc(size_t size) {
  if (next_call_fails) {
    next_call_fails = false;
    return NULL;
  }
  return __real_malloc(size);
}
