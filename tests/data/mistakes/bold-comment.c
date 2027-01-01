#include "example.h"

/**
 * Do what this case plants.
 *
 * **Only once:** a second call gives another number.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_bold_comment(int number);

/** {@inheritdoc} */
int example_bold_comment(int number) {
  // Go on.
  return 2 * number;
}
