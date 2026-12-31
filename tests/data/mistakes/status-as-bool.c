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
int example_status_as_bool(int number);

/** {@inheritdoc} */
int example_status_as_bool(int number) {
  bool more = save(number);
  return more ? 2 : 1;
}
