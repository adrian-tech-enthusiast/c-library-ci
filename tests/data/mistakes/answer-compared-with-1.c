#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int is_ready
 *   Anything but 0 when it is ready.
 *
 * @return int
 *   The answer.
 */
int example_answer_compared_with_1(int is_ready);

/** {@inheritdoc} */
int example_answer_compared_with_1(int is_ready) {
  if (is_ready == 1) {
    return 2;
  }
  return 3;
}
