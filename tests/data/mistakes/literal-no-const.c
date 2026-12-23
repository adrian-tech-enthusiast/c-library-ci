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
 * @return char*
 *   The answer.
 */
char *example_literal_no_const(int value);

/** {@inheritdoc} */
char *example_literal_no_const(int value) {
  // Give.
  char *text = "abc";
  if (value == 1) {
    return text;
  }
  return NULL;
}
