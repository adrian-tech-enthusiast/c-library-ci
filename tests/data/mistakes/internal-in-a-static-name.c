#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Add one.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
static int example_internal_add_one(int number) {
  return number + 1;
}

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_static_name(int number);

/** {@inheritdoc} */
int example_static_name(int number) {
  return example_internal_add_one(number);
}
