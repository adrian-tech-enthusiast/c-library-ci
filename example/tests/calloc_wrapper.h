#ifndef CALLOC_WRAPPER_H
#define CALLOC_WRAPPER_H

#include <stddef.h>

/**
 * Make the next call to calloc() fail; the ones after it work again.
 *
 * library.conf names calloc in TEST_WRAPS, so the linker sends every call to
 * __wrap_calloc() below, and __real_calloc() is the real one.
 */
void fail_next_calloc(void);

/**
 * Stand in for calloc() in the test program.
 *
 * @param size_t count
 *   The number of members.
 * @param size_t size
 *   The size of one member.
 *
 * @return void*
 *   What calloc() returns, or NULL once after fail_next_calloc().
 */
void *__wrap_calloc(size_t count, size_t size);

#endif /* CALLOC_WRAPPER_H */
