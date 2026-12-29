/**
 * @file malloc_wrapper.h
 * @brief Let a test make the next malloc() fail.
 *
 * Copyright 2026 Adrián Morelos
 * SPDX-License-Identifier: Apache-2.0
 */

#ifndef MALLOC_WRAPPER_H
#define MALLOC_WRAPPER_H

#include <stddef.h>

/**
 * Make the next call to malloc() fail; the ones after it work again.
 *
 * library.conf names malloc in TEST_WRAPS, so the linker sends every call to
 * __wrap_malloc() below, and __real_malloc() is the real one.
 */
void fail_next_malloc(void);

/**
 * Stand in for malloc() in the test program.
 *
 * @param size_t size
 *   The number of bytes to allocate.
 *
 * @return void*
 *   What malloc() returns, or NULL once after fail_next_malloc().
 */
void* __wrap_malloc(size_t size);

#endif // MALLOC_WRAPPER_H
