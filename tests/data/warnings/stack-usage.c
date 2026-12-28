#include <string.h>

int example_internal_count_letter(const char *text);

/**
 * Count a letter, with 9,000 bytes from the program's stack.
 *
 * @param const char *text
 *   The text.
 *
 * @return int
 *   How often the text has an "e".
 */
int example_internal_count_letter(const char *text) {
  char copy[9000] = "";
  size_t length = strlen(text);
  if (length >= sizeof(copy)) {
    return 0;
  }
  memcpy(copy, text, length);
  int count = 0;
  for (size_t i = 0; i < length; i++) {
    count += (copy[i] == 'e');
  }
  return count;
}
