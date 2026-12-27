#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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
int example_dropped_without_a_reason(int number);

/** {@inheritdoc} */
int example_dropped_without_a_reason(int number) {
  char text[8] = "";
  (void)snprintf(text, sizeof(text), "%d", number);
  return text[0];
}
