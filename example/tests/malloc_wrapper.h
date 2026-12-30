/*
  +----------------------------------------------------------------------+
  | Copyright 2026 Adrián Morelos                                        |
  +----------------------------------------------------------------------+
  | This source file is subject to the Apache License 2.0 that is        |
  | bundled with this package in the file LICENSE, and is available      |
  | through the World Wide Web at                                        |
  | <https://www.apache.org/licenses/LICENSE-2.0>.                       |
  |                                                                      |
  | SPDX-License-Identifier: Apache-2.0                                  |
  +----------------------------------------------------------------------+
  | Author: Adrián Morelos <https://github.com/adrian-tech-enthusiast>   |
  +----------------------------------------------------------------------+
*/

/**
 * @file malloc_wrapper.h
 * @brief Let a test make the next malloc() fail.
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
