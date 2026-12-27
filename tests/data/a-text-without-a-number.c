#include <stdio.h>

int example_internal_say(FILE *file);

/**
 * Write a text that gcc would hand to fwrite().
 *
 * @param FILE *file
 *   The stream.
 *
 * @return int
 *   What fprintf() returns.
 */
int example_internal_say(FILE *file) {
  fprintf(file, "A text without a number.\n");
  return 0;
}
