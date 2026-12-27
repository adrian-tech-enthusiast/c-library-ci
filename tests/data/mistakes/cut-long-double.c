#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param long double number
 *   A number.
 *
 * @return long double
 *   The answer.
 */
long double example_cut_long_double(long double number);

/** {@inheritdoc} */
long double example_cut_long_double(long double number) {
  return number * 0.6931471805599453094172L;
}
