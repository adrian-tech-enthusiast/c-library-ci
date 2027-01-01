#include <stdlib.h>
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
int example_size_of_another_type(int number);

/** {@inheritdoc} */
int example_size_of_another_type(int number) {
  double *values = malloc(sizeof(double));
  if (values == NULL) {
    return 1;
  }
  values[0] = (double)number;
  int answer = (values[0] > 2.0) ? 2 : 1;
  free(values);
  return answer;
}
