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
 * @file greeting_main.c
 * @brief A program whose output is compared with a file.
 */

#include <stdio.h>
#include <stdlib.h>
#include "../include/example.h"

/**
 * Print a greeting twice.
 *
 * It is a program of OUTPUT_TESTS: the build compares what it prints with
 * tests/expected/greeting.txt.
 *
 * @return int
 *   EXIT_SUCCESS, or EXIT_FAILURE when there is no memory left.
 */
int main(void) {
  char *greeting = example_repeat("hello ", 2);
  if (greeting == NULL) {
    return EXIT_FAILURE;
  }
  printf("%s\n", greeting);
  free(greeting);
  return EXIT_SUCCESS;
}
