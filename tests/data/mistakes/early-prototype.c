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
static int add_one(int number);

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_early_prototype(int number);

/** {@inheritdoc} */
int example_early_prototype(int number) {
  return add_one(number);
}

/** {@inheritdoc} */
static int add_one(int number) {
  return number + 1;
}
