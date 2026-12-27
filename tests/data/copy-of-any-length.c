#include <stddef.h>
#include <string.h>

/**
 * Count the letters of a text of at most 15.
 *
 * @param const char *text
 *   The text.
 * @param size_t length
 *   Its length. A larger one than 15 writes past the array: only the hardening of the
 *   files sees that.
 *
 * @return size_t
 *   The number of the letters.
 */
size_t example_internal_count(const char *text, size_t length);

/** {@inheritdoc} */
size_t example_internal_count(const char *text, size_t length) {
  char copy[16] = "";
  memcpy(copy, text, length);
  return strlen(copy);
}
