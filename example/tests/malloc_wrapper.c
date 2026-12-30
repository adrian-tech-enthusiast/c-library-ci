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
 * @file malloc_wrapper.c
 * @brief The malloc() that the linker puts in the place of the real one.
 */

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
void* __real_malloc(size_t size);

/**
 * Anything but 0 when the next call to malloc() fails.
 */
static int next_call_fails = 0;

/** {@inheritdoc} */
void fail_next_malloc(void) {
  next_call_fails = 1;
}

/** {@inheritdoc} */
void* __wrap_malloc(size_t size) {
  if (next_call_fails != 0) {
    next_call_fails = 0;
    return NULL;
  }
  return __real_malloc(size);
}
