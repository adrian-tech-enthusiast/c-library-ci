#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Compare two numbers.
 */
typedef int (*example_order)(int first, int second);

/**
 * Do what this case plants.
 *
 * @param example_order compare
 *   The function that compares.
 *
 * @return int
 *   The answer.
 */
int example_type_of_a_function(example_order compare);

/** {@inheritdoc} */
int example_type_of_a_function(example_order compare) {
  return compare(1, 2);
}
