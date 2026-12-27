#include <stdio.h>
#undef RULES_FIRST
# undef RULES_SECOND
#define RULES_UNDEFINED 3

struct open_end {
  int count;
  int values[];
};

struct small_fields {
  unsigned flag : 1;
  struct pair *pair : 3;
  unsigned : 3;
  int whole;
  int list[3];
};

extern const int rules_values[];
static const int rules_list[] = {1, 2};

typedef char *rules_text;
typedef const struct pair *rules_pair_pointer;
typedef struct pair rules_pair;
typedef int (*rules_call)(int *value);
typedef char *(*rules_maker)(void);

int rules_print(const char *format, ...);

static int levels(char ***deep, char **list, const int values[]) {
  int ****deeper = NULL;
  int **flat = NULL;
  int product = 2 * 3 * 4;
  return product;
}

static int conditions(int count) {
  if (0) {
    count = 1;
  } else if (true) {
    count = 2;
  } else {
    count = 3;
  }
  if (false) {
    count = 4;
  }
  while (0) {
    count = 5;
  }
  while (1) {
    count = 6;
  }
  while (true) {
    count = 7;
  }
  if (1) {
    count = 8;
  }
  if (count) {
    count = 9;
  }
  if (0 == count) {
    count = 10;
  }
  switch (count) {
    case 3:
      count = 11;
      break;
    default:
      break;
  }
  count = (count == 3) ? 12 : 13;
  return (count == 3) ? 14 : 15;
again:
  count = 16;
  return count;
}

static int questions(double value, struct reader *reader, int count) {
  if (isfinite(value) != 0) {
    count = 1;
  }
  int is_number = 0 == isnan(value);
  if (isdigit(count) == 0 && rules_is_ready(count) == 1) {
    count = 2;
  }
  if (rules_has_room(count, rules_length("a")) != 1 || reader->rules.can_grow(3) == 0) {
    count = 3;
  }
  if (0 != reader->rules.can_grow(3)) {
    count = 4;
  }
  if (isfinite(value) && !isnan(value) && !rules_is_ready(count)) {
    count = 5;
  }
  if (reader->is_started != 0 && is_number == 1) {
    count = 6;
  }
  if (rules_compare("a", "b") == 0 && rules_island(3) == 0 && rules_history(3) == 1) {
    count = 7;
  }
  if (signbit(value) == signbit(3.0) || rules_is_ready(3) == count) {
    count = 8;
  }
  return isspace(count)
    != 0;
}
