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
 * @file example.c
 * @brief The two functions of the library, with every check of what they get.
 */

#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "../include/example.h"

/** {@inheritdoc} */
char* example_repeat(const char *text, size_t count) {
  if (text == NULL) {
    return NULL;
  }

  // Refuse a result whose length, with its zero byte, doesn't fit.
  size_t text_length = strlen(text);
  if (text_length > 0 && count > (SIZE_MAX - 1) / text_length) {
    return NULL;
  }

  // Allocate the result, with room for its zero byte.
  char *result = malloc(text_length * count + 1);
  if (result == NULL) {
    return NULL;
  }
  for (size_t i = 0; i < count; i++) {
    memcpy(result + i * text_length, text, text_length);
  }
  result[text_length * count] = '\0';
  return result;
}

/**
 * Tell whether the sum of two numbers fits in an int.
 *
 * @param int first
 *   The first number.
 * @param int second
 *   The second number.
 *
 * @return bool
 *   true when it fits.
 */
static bool sum_is_in_range(int first, int second) {
  if (second > 0) {
    return first <= INT_MAX - second;
  }
  return first >= INT_MIN - second;
}

/** {@inheritdoc} */
int example_add(int first, int second, int *sum) {
  if (sum == NULL) {
    return 1;
  }

  // Refuse a sum that doesn't fit, before adding.
  if (!sum_is_in_range(first, second)) {
    return 1;
  }
  *sum = first + second;
  return 0;
}
