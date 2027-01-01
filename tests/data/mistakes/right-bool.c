#include <ctype.h>
#include <math.h>
#include <stdbool.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int count
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_right_bool(int count);

/** {@inheritdoc} */
int example_right_bool(int count) {
  bool is_large = (count > 100);
  bool more = true;
  while (more && !is_large) {
    more = false;
  }
  if (more == is_large) {
    return 1;
  }
  if (isdigit(count) || isgreater(count, 2.0) || signbit((double)count)) {
    return 2;
  }
  return more ? 100 : count;
}
