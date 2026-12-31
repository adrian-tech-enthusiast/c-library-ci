#include <stdbool.h>
#include <stddef.h>
#include "example.h"

/**
 * The size of the text of a number.
 */
#define NUMBER_SIZE 16

/**
 * Write the last digit of a number, again and again.
 *
 * @param int number
 *   The number.
 * @param char text_out[const static NUMBER_SIZE]
 *   Receives the text.
 *
 * @return bool
 *   true when it is written.
 */
static bool write_number(int number, char text_out[const static NUMBER_SIZE]) {
  for (size_t i = 0; i < NUMBER_SIZE; i++) {
    text_out[i] = (char)('0' + number % 10);
  }
  return true;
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
int example_const_static_array_with_answer(int number);

/** {@inheritdoc} */
int example_const_static_array_with_answer(int number) {
  char text[NUMBER_SIZE];
  if (!write_number(number, text)) {
    return 1;
  }
  return text[0];
}
