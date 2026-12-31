#include "order-of-functions.h"

static int count_first(const char *text);
static int count_deep(const char *text, int level);
static const char* find_word(const char *text);
static int is_number(int number) {
  return number > 2;
}
static int (*count_hook)(const char *text);
static int limit = 3;

static int count_other(const char *text) {
  return count_first(text) + count_third(text) + limit;
}
static int count_first(const char *text) {
  return (find_word(text) != NULL) ? count_hook(text) : 0;
}
static int count_group(const char *text, int level) {
  return count_deep(text, level + 1);
}
static int count_list(const char *text, int level) {
  return count_group(text, level);
}
static int count_deep(const char *text, int level) {
  return (level < 3) ? count_list(text, level) : 0;
}
static const char* find_word(const char *text) {
  return text;
}

static int is_word(char *text, const char *other, FILE *stream, int (*compare)(int *first), size_t count) {
  return text == other;
}
int word_has_letters(const struct word *word, const char *const *names, char *const *places, int counts[], const int limits[]) {
  return word != NULL;
}
int word_has_place(const char *text, struct word *const word, struct word **list) {
  return word != NULL;
}
int word_count(struct word *word) {
  return word->count;
}
int word_has_size(const struct word *word, int *size_out, int *timeout) {
  return word != NULL;
}
