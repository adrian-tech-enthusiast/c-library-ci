#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param const int *values
 *   The values.
 *
 * @return int
 *   The answer.
 */
int example_variable_only_read(const int *values);

/** {@inheritdoc} */
int example_variable_only_read(const int *values) {
  int numbers[2] = {1, 2};
  int *first = &numbers[values[0]];
  return *first;
}
