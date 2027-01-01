#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_own_answer_dropped(int number);

/**
 * Double a number.
 *
 * @param int *number
 *   The number.
 *
 * @return int
 *   The number from before.
 */
static int double_number(int *number) {
  int earlier_number = *number;
  *number *= 2;
  return earlier_number;
}

/** {@inheritdoc} */
int example_own_answer_dropped(int number) {
  int doubled_number = number;
  (void)double_number(&doubled_number); // Nobody asks for the number from before.
  return doubled_number;
}
