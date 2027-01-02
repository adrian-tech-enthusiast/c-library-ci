#ifndef CALLBACKS_H
#define CALLBACKS_H

// The right forms.
typedef double (*word_uniform_function)(void *context);
typedef int (*word_visit_function)(size_t item, void *workspace, const void *context);
typedef int (*word_count_function)(size_t item, size_t count);
typedef int (*word_other_function)(void *state, size_t item);
typedef int (*word_struct_function)(const struct word_context *context, size_t item);
typedef int (*word_nested_function)(void (*context)(void), size_t item);
struct word_job {
  int (*start)(size_t item, void *workspace, void *context);
  void *context;
  size_t count;
};
int word_each(char letter, int (*visit)(char letter, void *context), void *context, size_t count);
int word_run(void *context, size_t count);
int (word_in_brackets)(void *context, size_t count);
void word_fill(double (*rows)[3], void *context, size_t count);
static inline int word_value(const int *value, void *context, size_t count) {
  return word_look((*value), context, count);
}

// The wrong ones.
typedef int (*word_early_function)(void *context, size_t item);
typedef int (*word_long_function)(
  size_t item,
  const void *context,
  void *workspace
);
struct word_other_job {
  int (*start)(size_t item, void *workspace, void *context);
  int (*stop)(void *context, int exit_code);
};
int word_all(int (*visit)(void *context, char letter), void *context);
void word_both(void (*const outer)(char letter, int (*inner)(void *const context, int step)));
void word_plain(void (*)(void *context, int step));

#endif // CALLBACKS_H
