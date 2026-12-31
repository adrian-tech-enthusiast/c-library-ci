#include <stdbool.h>
#include "example.h"

/**
 * The answers of the library.
 */
enum example_answer {
  EXAMPLE_OK = 0, // It is done.
  EXAMPLE_REFUSED = 1, // It is refused.
};

/**
 * Save a number.
 *
 * @param int number
 *   A number.
 *
 * @return enum example_answer
 *   EXAMPLE_REFUSED when it is below 0.
 */
static enum example_answer save(int number) {
  return (number < 0) ? EXAMPLE_REFUSED : EXAMPLE_OK;
}

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_right_status(int number);

/** {@inheritdoc} */
int example_right_status(int number) {
  bool is_saved = (save(number) == EXAMPLE_OK);
  enum example_answer answer = is_saved ? EXAMPLE_OK : EXAMPLE_REFUSED;
  return (answer != EXAMPLE_REFUSED && is_saved) ? 2 : 1;
}
