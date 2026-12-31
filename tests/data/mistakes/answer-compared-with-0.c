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
int example_answer_compared_with_0(int count);

/** {@inheritdoc} */
int example_answer_compared_with_0(int count) {
  bool is_large = (count > 100);
  return (is_large != 0) ? 100 : count;
}
