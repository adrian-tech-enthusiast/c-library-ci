#include "example.h"

/**
 * The answers of the library.
 */
enum example_answer {
  EXAMPLE_OK = 0, // It is done.
  EXAMPLE_REFUSED = 1, // It is refused.
};

/**
 * Save nothing, and say how it went.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   EXAMPLE_REFUSED when it is below 0.
 */
static int save(int number) {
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
int example_status_name_as_int(int number);

/** {@inheritdoc} */
int example_status_name_as_int(int number) {
  int answer = save(number);
  return answer + 1;
}
