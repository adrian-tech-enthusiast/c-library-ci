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
 * @return enum example_answer
 *   The answer.
 */
enum example_answer example_true_as_status(int number);

/** {@inheritdoc} */
enum example_answer example_true_as_status(int number) {
  if (number > 2) {
    return EXAMPLE_REFUSED;
  }
  return true;
}
