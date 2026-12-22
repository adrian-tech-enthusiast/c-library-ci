#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "../include/example.h"

/** {@inheritdoc} */
char *example_repeat(const char *text, size_t count) {
  if (text == NULL) {
    return NULL;
  }

  // Refuse a result whose length, with its null character, doesn't fit.
  size_t text_length = strlen(text);
  if (text_length > 0 && count > (SIZE_MAX - 1) / text_length) {
    return NULL;
  }

  // calloc() sets the null character too.
  char *result = calloc(text_length * count + 1, 1);
  if (result == NULL) {
    return NULL;
  }
  for (size_t i = 0; i < count; i++) {
    memcpy(result + i * text_length, text, text_length);
  }
  return result;
}

/** {@inheritdoc} */
int example_add(int first, int second, int *sum) {
  if (sum == NULL) {
    return -1;
  }

  // Refuse a sum that doesn't fit, before adding.
  if ((second > 0 && first > INT_MAX - second) || (second < 0 && first < INT_MIN - second)) {
    return -1;
  }
  *sum = first + second;
  return 0;
}
