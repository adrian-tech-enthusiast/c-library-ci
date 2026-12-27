#include <string.h>
#include "../include/example.h"
#include "letters.h"

/** {@inheritdoc} */
size_t example_internal_count_letters(const char *text) {
  // The other file of the library has this function, and a program can call it too.
  int sum = 0;
  int status = example_add(1, 2, &sum);
  return (status == 0) ? strlen(text) : 0;
}
