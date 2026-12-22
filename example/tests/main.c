#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../include/example.h"
#include "calloc_wrapper.h"

/**
 * Print one check's result.
 *
 * @param const char *description
 *   What the check expects.
 * @param bool passed
 *   Whether it holds.
 *
 * @return int
 *   0 when it holds, 1 when it doesn't.
 */
static int check(const char *description, bool passed) {
  printf("%s: %s\n", passed ? "PASS" : "FAIL", description);
  return passed ? 0 : 1;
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
  failures += check("a text is repeated", three_times != NULL && strcmp(three_times, "abcdeabcdeabcde") == 0);
  free(three_times);
  char *no_times = example_repeat("abcde", 0);
  failures += check("no repeats give an empty text", no_times != NULL && strcmp(no_times, "") == 0);
  free(no_times);

  // What it refuses.
  failures += check("no text gives NULL", example_repeat(NULL, 1) == NULL);
  failures += check("a result too long for a size_t gives NULL", example_repeat("abcde", SIZE_MAX / 2) == NULL);
  fail_next_calloc();
  failures += check("no memory gives NULL", example_repeat("abcde", 1) == NULL);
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
  int sum = 7;
  failures += check("two numbers are added", example_add(2, 3, &sum) == 0 && sum == 5);
  failures += check("the largest sum fits", example_add(INT_MAX - 1, 1, &sum) == 0 && sum == INT_MAX);
  failures += check("a sum that is too large is refused", example_add(INT_MAX, 1, &sum) == -1);
  failures += check("a sum that is too small is refused", example_add(INT_MIN, -1, &sum) == -1);
  failures += check("no place for the sum is refused", example_add(2, 3, NULL) == -1);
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
  return failures == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
