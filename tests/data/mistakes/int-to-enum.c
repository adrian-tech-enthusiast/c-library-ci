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
 * @return enum example_color
 *   The answer.
 */
enum example_color example_int_to_enum(int value);

/** {@inheritdoc} */
enum example_color example_int_to_enum(int value) {
  // Convert.
  return (enum example_color)value;
}
