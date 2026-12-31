#include <stdbool.h>
#include "plain-conditions.h"

#define IS_FAST 1
#define LONG_NUMBER 0.69314718055994530941723L
#define FULL_NUMBER 0.693147180559945309417232121458176568L

/**
 * Keep one word of a list.
 */
struct word {
  /** The text. */
  const char *text;
  /** The next word. */
  struct word *next;
  /** 1 when somebody asked for it. */
  int is_asked;
  /** The numbers of its lines. */
  int lines[4];
};

/**
 * Count the words, with variables that stand alone.
 *
 * @param const struct word* word
 * @param int count
 * @return int
 */
static int count_words(const struct word *word, int count) {
  int is_first = (word != NULL);
  int is_last = 0;
  bool is_done = true;
  if (word) {
    count_letters(word->text);
  }
  while (word->next) {
    is_last = word->is_asked && count > 2;
  }
  if (count > 2 && word->lines[0]) {
    is_last = count > 2 || *word->text;
  } else if (is_first) {
    is_last = is_first ? 1 : 0;
  } else {
    is_last = 2;
  }
  do {
    is_last = (word && is_last) || is_last;
  } while (is_last);
  for (int i = 0; count; i++) {
    count_letters(word->text);
  }
  return is_first && is_last;
}

/**
 * Count the words, with a comparison each time.
 *
 * @param const struct word* word
 * @param int count
 * @return int
 */
static int count_right(const struct word *word, int count) {
  int is_first = word != NULL && is_word(word) && word->lines[0] != 0;
  if (is_word(word) || !is_word(word->next)) {
    return (count == 0) ? is_first : word->lines[0];
  }
  if (IS_FAST) {
    return count & word->is_asked;
  }
  while (count == word->is_asked && word->next != word) {
    return -count;
  }
  return word->lines[count] == count || count < 3;
}

/**
 * Compare answers with 1.
 *
 * @param const struct word* word
 * @param int count
 * @return int
 */
static int compare_answers(const struct word *word, int count) {
  int has_words[2] = {0};
  if (word->is_asked == 1 || has_words[count] != 1) {
    return word->lines[1] == 1;
  }
  return count == 1;
}

/**
 * Leave results out.
 *
 * @param struct word* word
 */
static void leave_results(struct word *word) {
  (void)count_words(word, 1);
  // It refuses only NULL, and the word is there.
  (void)count_words(word, 2);
  (void)count_words(word, 3);
  word->is_asked = 0;
  (void)count_words(word, 4);
  (void)count_words(word, 5); // The same.
  (void)word;
  (void)count_right(word, 6);
  (void)count_right(word, 7); // It refuses only NULL.
}

/**
 * Leave one of these results out, in another function.
 *
 * @param struct word* word
 */
static void leave_another(struct word *word) {
  (void)count_words(word, 1);
}

/**
 * Calculate with long constants.
 *
 * @return long double
 */
static long double calculate_long(void) {
  long double sum = 0.5L + 0.000000000000000000000001L + 1.3132616875182228340L;
  sum = sum + 3.14159265358979323846264338327950288L + 1e-4000L + 6.054601895401185884531861e-39l;
  return sum + 3.14159265358979323846264338327950288419L + 3.141592653589793238462;
}

/**
 * Leave two results out, with one comment for both lines.
 *
 * @param struct word* word
 */
static void leave_two(struct word *word) {
  // A test asks for both.
  (void)count_words(word, 1);
  (void)count_right(word, 2);
}

/**
 * Add two constants, with one digit too few to be cut off and with exactly enough.
 *
 * @return long double
 */
static long double add_constants(void) {
  return 0.123456789012345678L + 1.234567890123456789L;
}
