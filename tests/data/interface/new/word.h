#ifndef WORD_H
#define WORD_H

#include <stddef.h>

#define WORD_TEXT_SIZE 32
#define WORD_LIMIT 20

enum word_status {
  WORD_OK = 0,
  WORD_MISSING = 1,
  WORD_LONG = 3,
  WORD_EMPTY = 4,
};

enum word_kind {
  WORD_NOUN,
  WORD_NAME,
  WORD_VERB,
};

struct word_list {
  const char **words;
  size_t count;
  size_t room;
};

struct word_counter;

typedef int (*word_visit_function)(const char *text, void *state);

typedef unsigned int word_place;

extern const char *const word_language;

/**
 * The same function: another name for the parameter, and a comment.
 */
size_t word_measure(const char *text /* the word */);
int word_count(const struct word_list *list);
int word_visit(const struct word_list *list, void *context, word_visit_function visit);
void word_internal_reset(struct word_list *list, int is_hard);
char* word_join(const char *first, const char *second);

_Static_assert(WORD_LIMIT >= 20, "a limit of at least 20");

static inline size_t word_double(size_t count) {
  return count + count;
}

#endif /* WORD_H */
