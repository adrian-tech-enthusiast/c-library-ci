#ifndef SHARED_FUNCTIONS_H
#define SHARED_FUNCTIONS_H

struct word_list { char *(*word_run)(int count); int (*word_internal_count)(void); };
typedef int (*word_read_function)(int count);
int word_internal_read(int count);
char* more_word_internal_copy(const char *text);
int word_read(int count);
int word_internal(int count);
int internal_read(int count);
int more_internal_read(int count);
int word_internal_(int count);
static inline int word_double(int count) {
  return 2 * word_internal_read(count);
}
static inline int word_internal_double(int count) {
  static int calls = 0;
  return 2 * word_read(count);
}
static int word_total;
int word_internal_write(int count);
#endif // SHARED_FUNCTIONS_H
