/**
 * @file example.c
 * @brief Add 1 to a value.
 */

#include <assert.h>
#include <ctype.h>
#include <errno.h>
#include <math.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_file_comment_with_another_name(int value);

/** {@inheritdoc} */
int example_file_comment_with_another_name(int value) {
  // Add.
  return value + 1;
}
