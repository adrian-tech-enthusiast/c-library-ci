#include "example.h"

/**
 * What came out of a look at a number.
 */
enum example_look_status {
  EXAMPLE_LOOK_OK = 0,
  EXAMPLE_LOOK_BAD = 1,
};

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return enum example_look_status
 *   The answer.
 */
enum example_look_status example_is_ready(int number);

/** {@inheritdoc} */
enum example_look_status example_is_ready(int number) {
  return (number > 2) ? EXAMPLE_LOOK_OK : EXAMPLE_LOOK_BAD;
}
