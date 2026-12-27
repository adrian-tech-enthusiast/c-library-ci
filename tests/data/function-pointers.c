#include "function-pointers.h"

static int count_with(int (*order)(const char *, const char *), int count) {
  int (*local)(const char *first, const char *second) = order;
  double (*other)(struct word_job *job, double number) = NULL;
  int sum = 0;
  sum = count * (*order)("a", "b");
  if (other == NULL) {
    int (*inside)(short number) = NULL;
    (*local)("a", "b");
  }
  return (*local)("a", "b") + sum;
}
int word_sort(char **words, size_t count, int (*compare)(const char *first, const char *second)) {
  return count_with(compare, 3);
}
void word_wait(void (*wake)(void)) {
  wake();
}
static void take_unsigned(double (*measure)(struct word_job *, float number)) {
}
static void take_two(int (*first)(unsigned int number), int (*second)(unsigned int count)) {
}
static void take_list(double (*const measures[])(struct word_job *job, double number), size_t count) {
}
static void take_short(int (*read_short)(short)) {
  void *(*make)(size_t size) = NULL;
  void *(*make_other)(size_t size) = NULL;
}
static void take_letter(int (*read_letter)(char letter)) {
}
extern int (*hidden_hook)(const char *, long);
int use_hook(int (*hook)(const char *text, long size)) {
  static _Thread_local int (*last)(const char *, long) = NULL;
  static int is_ready = 0;
  register long (*fast)(long) = NULL;
  last = hook;
  return is_ready;
}
extern long (*slow)(long number);
static short (*alone)(long number);
