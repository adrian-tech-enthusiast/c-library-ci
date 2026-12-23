#include <stdio.h>

int say_it(FILE *file);

/**
 * Write a text that gcc would hand to fwrite().
 *
 * @param FILE *file
 *   The stream.
 *
 * @return int
 *   What fprintf() returns.
 */
int say_it(FILE *file) {
  fprintf(file, "A text without a number.\n");
  return 0;
}
