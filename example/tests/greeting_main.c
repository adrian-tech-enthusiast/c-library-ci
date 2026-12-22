#include <stdio.h>
#include <stdlib.h>
#include "../include/example.h"

// A program of OUTPUT_TESTS: the build compares what it prints with
// tests/expected/greeting.txt.
int main(void) {
  char *greeting = example_repeat("hello ", 2);
  if (greeting == NULL) {
    return EXIT_FAILURE;
  }
  printf("%s\n", greeting);
  free(greeting);
  return EXIT_SUCCESS;
}
