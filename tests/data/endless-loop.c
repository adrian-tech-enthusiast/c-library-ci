#include "../include/example.h"

/**
 * Count the steps until a number is reached.
 *
 * @param int number
 *   The number, 1 or more.
 *
 * @return int
 *   The steps.
 */
int example_internal_count_steps(int number);

/** {@inheritdoc} */
int example_internal_count_steps(int number) {
  int count = 0;
  for (;;) {
    count++;
    if (count >= number) {
      return count;
    }
  }
}
