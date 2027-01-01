#ifndef WORD_H
#define WORD_H

#include <stddef.h>

/* What a later version takes away. */
#define WORD_OLD_LIMIT 10

/* A room that grows: a caller's array is too small then. */
#define WORD_TEXT_SIZE 16

/* The same in both. */
#define WORD_LIMIT 20

enum word_status {
  WORD_OK = 0,
  WORD_MISSING = 1,
  WORD_LONG = 2,
};

/* The number of the second one depends on its place. */
enum word_kind {
  WORD_NOUN,
  WORD_VERB,
};

struct word_list;

struct word_list {
  const char **words;
  size_t count;
};

struct word_counter;

typedef int (*word_visit_function)(const char *word, void *context);

typedef size_t word_place;

extern const char *const word_language;

size_t word_measure(const char *word);
size_t word_count(const struct word_list *list);
int word_visit(const struct word_list *list, word_visit_function visit, void *context);
void word_internal_reset(struct word_list *list);
char* word_copy(const char *word);

_Static_assert(WORD_LIMIT == 20, "a limit of 20");

static inline size_t word_double(size_t count) {
  size_t result = count * 2;
  return result;
}

#endif /* WORD_H */
