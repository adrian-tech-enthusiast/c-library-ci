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
int example_compared_bool(int count);

/** {@inheritdoc} */
int example_compared_bool(int count) {
  bool more = (count > 100);
  return (more == 0) ? 100 : count;
}
