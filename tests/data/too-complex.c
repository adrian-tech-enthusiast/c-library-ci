#include <stdlib.h>
#include <string.h>

/**
 * Count a check that fails.
 */
static int check(int is_right) {
  if (is_right == 1) {
    return 0;
  }
  return 1;
}

/**
 * Compare a copy of a text with another text.
 */
static int check_text(const char *text, const char *expected) {
  size_t length = strlen(text);
  char *copy = malloc(length + 1);
  if (copy == NULL) {
    return 1;
  }
  memcpy(copy, text, length + 1);
  int failures = check(strcmp(copy, expected) == 0);
  failures += check(strlen(copy) == strlen(expected));
  free(copy);
  return failures;
}

/**
 * Compare some texts. There is no mistake in it, but it has more ways than the
 * analyzer follows.
 */
int check_texts(const char **texts, const char **expected);
int check_texts(const char **texts, const char **expected) {
  int failures = 0;
  for (int i = 0; i < 4; i++) {
    failures += check_text(texts[i], expected[i]);
    failures += check_text(expected[i], texts[i]);
  }
  for (int i = 0; i < 4; i++) {
    if (failures > i) {
      failures += check_text(texts[i], expected[0]);
    }
  }
  return failures;
}
