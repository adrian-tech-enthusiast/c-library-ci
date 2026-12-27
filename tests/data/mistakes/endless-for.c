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
int example_endless_for(int number);

/** {@inheritdoc} */
int example_endless_for(int number) {
  int count = 0;
  for (;;) {
    count++;
    if (count >= number) {
      return count;
    }
  }
}
