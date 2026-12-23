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
