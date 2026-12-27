#ifndef FUNCTION_POINTERS_H
#define FUNCTION_POINTERS_H

typedef int (*word_order_function)(const char *first, const char *second);
typedef void (*word_two_function)(int (*inner)(char letter), int count);
int word_sort(char **words, size_t count, int (*compare)(const char *first, const char *second));
void word_sort_all(char **words, word_order_function compare);
void word_wait(void (*wake)(void));
struct word_job {
  void (*start)(void *context);
  void (*stop)(void *state);
  double (*measure)(struct word_job *job, double);
  int count;
};
int (*word_hook)(int first);
int word_set_hook(int (*hook)(int first));
#endif // FUNCTION_POINTERS_H
