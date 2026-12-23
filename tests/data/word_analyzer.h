#ifndef WORD_ANALYZER_H
#define WORD_ANALYZER_H

#include <stdlib.h>
#include <string.h>

/**
 * Show gcc's analyzer what word_copy() does, the only function of word.h.
 *
 * @param const char *word
 *   The word.
 *
 * @return char*
 *   The copy, or NULL.
 */
static inline char *word_copy(const char *word) {
  size_t size = strlen(word) + 1;
  char *copy = malloc(size);
  if (copy != NULL) {
    memcpy(copy, word, size);
  }
  return copy;
}

#endif // WORD_ANALYZER_H
