#include <stdio.h>

extern int rules_total;
extern int rules_other(int first);

static void change_parameters(int value, unsigned count, const char *text, int list[3], int (*run)(int), example_type type, struct pair pair, const example_type *shown) {
  value = 1;
  value += 2;
  count++;
  --count;
  text += 1;
  list = NULL;
  run = NULL;
  type = 3;
  shown = NULL;
  for (value = 0; value < 3; value++) {
    pair = other;
  }
}

static void keep_parameters(int value, int *target, struct pair *pair, struct pair copy) {
  int other = value;
  int count = 3;
  count++;
  *target = value;
  target[0] = value;
  pair->value = 1;
  pair->next.value = 2;
  copy.first = 3;
  if (value == 3) {
    other = value;
  }
  for (int i = 0; i < 3; i++) {
    int value = 3;
    other = value;
  }
  run(value, other);
}

static void change_counters(int count) {
  int total = 0;
  for (int i = 0; i < count; i++) {
    i = 3;
  }
  for (int i = 0; i < count; i += 2) {
    if (total == 3) {
      i--;
    }
  }
  for (int i = 0; i < count; i++) {
    total++;
    list[i] = 3;
    for (int j = 0; j < count; j++) {
      total = i + j;
    }
  }
  for (;;) {
    total++;
  }
  for (int i = 0; i < count; i++)
    total++;
}

static int* keep_values(void) {
  static int calls = 0;
  static const char *name = "a";
  static const char *names[] = {"a", "b"};
  static int (*hook)(const int value);
  static struct pair pair;
  static const int limit = 3;
  static const int product = 3 * 2;
  static const int constant_table[3 * 2];
  static const char *const constant_name = "a";
  static const char *const constant_names[] = {"a", "b"};
  static int (*const constant_hook)(int value) = NULL;
  const int plain = 3;
  return NULL;
}

static double needless_consts(const int count, const double *values, size_t const length, const enum rules_size size, const struct pair pair, const char *const name) {
  const double first = values[0];
  int const second = 3;
  const unsigned long long int third = 3;
  const uint_least8_t fourth = 3;
  const size_t fifth = length;
  const enum rules_size sixth = size;
  enum rules_size const seventh = size;
  for (const int i = 3; count < 3;) {
    const _Bool is_last = (count == 3);
  }
  const double *shown = values;
  const int table[] = {1, 2};
  const struct pair copy = pair;
  int *const target = &rules_total;
  static const int limit = 3;
  const void *block = NULL;
  const rules_number_type unknown = 3;
  const ssize_t eighth = 3;
  const pid_t ninth = 3;
  struct inner {
    int plain;
  };
  return (const double)first + sizeof(const int);
}

struct rules_fields {
  const int field;
  int (*run)(const int value, const char *text);
};
const int rules_limit = 3;

#include <math.h>
#define RULES_LATE 1
# include "late.h"
