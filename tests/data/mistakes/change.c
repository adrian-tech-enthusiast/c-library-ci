#include "example.h"

/** {@inheritdoc} */
int example_change(int *value) {
  // Change it.
  *value = 1;
  return 1;
}
