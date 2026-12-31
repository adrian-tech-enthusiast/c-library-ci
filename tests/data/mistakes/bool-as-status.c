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
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_bool_as_status(int number);

/** {@inheritdoc} */
int example_bool_as_status(int number) {
  bool more = (number > 2);
  enum example_answer answer = more;
  return (answer == EXAMPLE_OK) ? 2 : 1;
}
