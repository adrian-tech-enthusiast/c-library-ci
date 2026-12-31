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
 * @file main.c
 * @brief The tests of both functions, also with a malloc() that fails.
 */

#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../include/example.h"
#include "malloc_wrapper.h"

/**
 * Print one check's result.
 *
 * @param const char *description
 *   What the check expects.
 * @param bool is_right
 *   true when it holds.
 *
 * @return int
 *   0 when it holds, 1 when it doesn't.
 */
static int check(const char *description, bool is_right) {
  printf("%s: %s\n", is_right ? "PASS" : "FAIL", description);
  return is_right ? 0 : 1;
}

/**
 * Check example_repeat().
 *
 * @return int
 *   The number of checks that failed.
 */
static int test_example_repeat(void) {
  int failures = 0;

  // The text, three times and no times.
  char *three_times = example_repeat("abcde", 3);
  bool is_repeated = three_times != NULL && strcmp(three_times, "abcdeabcdeabcde") == 0;
  failures += check("a text is repeated", is_repeated);
  free(three_times);
  char *no_times = example_repeat("abcde", 0);
  bool is_empty = no_times != NULL && strcmp(no_times, "") == 0;
  failures += check("no repeats give an empty text", is_empty);
  free(no_times);
  char *no_letters = example_repeat("", 3);
  bool is_still_empty = no_letters != NULL && strcmp(no_letters, "") == 0;
  failures += check("an empty text stays empty", is_still_empty);
  free(no_letters);

  // What it refuses.
  const char *no_text = example_repeat(NULL, 1);
  failures += check("no text gives NULL", no_text == NULL);
  const char *too_long = example_repeat("abcde", SIZE_MAX / 2);
  failures += check("a result too long for a size_t gives NULL", too_long == NULL);
  fail_next_malloc();
  const char *no_memory = example_repeat("abcde", 1);
  failures += check("no memory gives NULL", no_memory == NULL);
  return failures;
}

/**
 * Check example_add().
 *
 * @return int
 *   The number of checks that failed.
 */
static int test_example_add(void) {
  int failures = 0;

  // Sums that fit.
  int sum = 7;
  int status = example_add(2, 3, &sum);
  failures += check("two numbers are added", status == 0 && sum == 5);
  status = example_add(INT_MAX - 1, 1, &sum);
  failures += check("the largest sum fits", status == 0 && sum == INT_MAX);
  status = example_add(INT_MIN + 1, -1, &sum);
  failures += check("the smallest sum fits", status == 0 && sum == INT_MIN);

  // What it refuses, and leaves the sum as it was.
  sum = 7;
  status = example_add(INT_MAX, 1, &sum);
  failures += check("a sum that is too large is refused", status == 1 && sum == 7);
  status = example_add(INT_MIN, -1, &sum);
  failures += check("a sum that is too small is refused", status == 1 && sum == 7);
  status = example_add(2, 3, NULL);
  failures += check("no place for the sum is refused", status == 1);
  return failures;
}

/**
 * Run every check.
 *
 * @return int
 *   EXIT_SUCCESS when every check holds, otherwise EXIT_FAILURE.
 */
int main(void) {
  int failures = test_example_repeat();
  failures += test_example_add();
  return (failures == 0) ? EXIT_SUCCESS : EXIT_FAILURE;
}
