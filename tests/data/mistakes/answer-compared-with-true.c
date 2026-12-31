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
int example_answer_compared_with_true(int count);

/** {@inheritdoc} */
int example_answer_compared_with_true(int count) {
  bool more = (count > 100);
  return (more == true) ? 100 : count;
}
