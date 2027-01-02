#ifndef WORDS_H
#define WORDS_H

#define WORD_LIMIT (12)

// The README names each of these, or they are no function that a program can call.
size_t word_count(const char *text);
int word_in_an_example(int number);
int word_reader_open(const char *path);
int word_reader_close(void);
void word_internal_reset(void);
static inline int word_half(int number) {
  word_hide(number);
  return word_hidden(number);
}
typedef int (*word_visit_function)(char letter);
typedef int word_plain_function(int number);
extern const size_t word_limit;
extern int (*word_hook)(int first);
extern const char word_table[sizeof(int)];
static const size_t WORD_SIZE = sizeof(int);
enum word_kind { WORD_KIND_SHORT = sizeof(int), WORD_KIND_LONG };
struct word_job {
  int (*start)(int first);
  char letters[sizeof(int)];
};
_Static_assert(sizeof(int) == 4, "an int has 4 bytes");

// The README doesn't name these in full.
size_t word_countl(const char *text);
int word_writer_open(const char *path);
int word_writer(void);
int word_reader(void);
static inline int word_double(int number) {
  return word_half(number) * (4);
}
int word_old_word_reader_open(void);
__attribute__((format(printf, 1, 2)))
void word_log_text(const char *format, ...);
enum word_kind word_kind_of(
  const char *text,
  int (*pick)(int first));
const char* const* word_names(void);

#endif // WORDS_H
