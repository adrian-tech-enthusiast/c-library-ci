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
 * @param char text_out[static NUMBER_SIZE]
 *   Receives the text.
 */
static void write_number(int number, char text_out[static NUMBER_SIZE]) {
  for (size_t i = 0; i < NUMBER_SIZE; i++) {
    text_out[i] = (char)('0' + number % 10);
  }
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
int example_right_static_array(int number);

/** {@inheritdoc} */
int example_right_static_array(int number) {
  char text[NUMBER_SIZE];
  write_number(number, text);
  return text[0];
}
