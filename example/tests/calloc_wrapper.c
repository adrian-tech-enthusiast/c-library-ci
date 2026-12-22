#include <stdbool.h>
#include "calloc_wrapper.h"

void *__real_calloc(size_t count, size_t size);

static bool next_call_fails = false;

/** {@inheritdoc} */
void fail_next_calloc(void) {
  next_call_fails = true;
}

/** {@inheritdoc} */
void *__wrap_calloc(size_t count, size_t size) {
  if (next_call_fails) {
    next_call_fails = false;
    return NULL;
  }
  return __real_calloc(count, size);
}
