#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_bool(int number);

/** {@inheritdoc} */
int example_bool(int number) {
  _Bool is_large = (number > 100);
  return (is_large != 0) ? 100 : number;
}
