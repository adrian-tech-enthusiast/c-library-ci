#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Tell whether the first value is there, and take it.
 *
 * @param int *values
 *   The values.
 *
 * @return int
 *   The answer.
 */
int example_has_value(int *values);

/** {@inheritdoc} */
int example_has_value(int *values) {
  if (values[0] == 0) {
    return 0;
  }
  values[0] = 0;
  return 1;
}
