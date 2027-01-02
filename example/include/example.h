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
 * @file example.h
 * @brief Repeat a text, and add two numbers without an overflow.
 *
 * The library keeps nothing between two calls, so several threads can use it at the same time.
 */

#ifndef EXAMPLE_H
#define EXAMPLE_H

#include <stddef.h>

/**
 * Repeat a text.
 *
 * @param const char *text
 *   The text; it ends with a zero byte.
 * @param size_t count
 *   How many times to repeat it; 0 gives an empty text.
 *
 * @return char*
 *   A new text, which the caller frees with free(). NULL when text is NULL,
 *   when the result would be too long for a size_t, or when there is no
 *   memory left.
 */
char* example_repeat(const char *text, size_t count);

/**
 * Add two numbers whose sum may not fit.
 *
 * @param int first
 *   The first number.
 * @param int second
 *   The second number.
 * @param int *sum
 *   Receives the sum; it stays as it was when the sum doesn't fit in an int.
 *
 * @return int
 *   0 on success, 1 when the sum doesn't fit or sum is NULL.
 */
int example_add(int first, int second, int *sum);

#endif // EXAMPLE_H
