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
typedef char* (*rules_maker)(void);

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
  int is_number = (0 == isnan(value));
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

static int plain_tests(int first, int second, const int *third, const char *text) {
  if ((first > 0) && (second > 0)) {
    first = 1;
  }
  if ((first + 2 < second) || !rules_is_ready(first)) {
    first = 2;
  }
  int is_same = (third == &first) && first == 3;
  int is_right = first == 3 || (third[(first > 2 && second > 2) ? 1 : 0] == 3);
  if ((!rules_is_ready(first)) && (rules_is_ready(second))) {
    first = 3;
  }
  for (int i = 0; (i < first) && is_same == 0; i++) {
    second = is_right ? 1 : 2;
  }
  rules_run((first > 2) && second == 2, second);
  int list[2] = {(first > 2) && second == 2, 3};
  if ((first > 0 && second > 0) || (first == 3 || second == 3)) {
    first = 4;
  }
  if ((first & 2) && (second | 1) && (first << 2)) {
    first = 5;
  }
  if (!(first > 0) && (first > 0) == (second > 0)) {
    first = 6;
  }
  if ((first == 0 ? 1 : 2) && (first + 2) * 3 > 4) {
    first = 7;
  }
  if ((int)text[0] > 3 && (unsigned)first > 3 && (first == second) != 1) {
    first = 8;
  }
  if ((first > second)) {
    first = 9;
  }
  if ((first == 3 != second) && ((rules_text)text)[0] == 'a') {
    first = 10;
  }
  if ((*third & 2) && (first == (int)sizeof(int) & 3)) {
    first = 11;
  }
  return (first > 0) && second > 0;
}

/** A size with two sides. */
struct rules_size {

  /** One side. */
  int width;

  /** The other side. */
  int height;
};

/** Two sizes. */
struct rules_pair {

  /** Both of them. */
  struct rules_size sizes[2];
};

static const struct rules_size smallest = {1, 2};
static const struct rules_size sizes[] = {{1, 2}, {3, 4}};
static const struct rules_size *const chosen[1] = {&smallest};

/** Fill structs with names, and without them. */
static int fill_structs(int side) {
  struct rules_size empty = {0};
  struct rules_size zeros = {0, 0};
  struct rules_size named = {.width = side, .height = 2};
  struct rules_size unnamed = {side, 2};
  struct rules_pair pair = {.sizes = {{side, 1}, {2, side}}};
  struct rules_pair other = {
    {{1, side}, {side, 1}},
  };
  int list[2] = {side, 3};
  named = (struct rules_size){.width = 3, .height = side};
  unnamed = (struct rules_size){3, side};
  empty = (struct rules_size){0};
  return empty.width + zeros.width + named.width + unnamed.width + pair.sizes[0].width + other.sizes[0].width + list[0] + sizes[0].width + chosen[0]->width;
}

static int answers_in_sums(const char *text, double value, int count) {
  count += isdigit(text[0]);
  count += (isdigit(text[1]) != 0);
  count = count - isnan(value);
  count = isupper(text[2]) * 3 + (0 != islower(text[3]));
  count = 2 + ((isspace(text[4]) == 0));
  count = (isfinite(value) > 0) ? count : signbit(value) != count;
  count += isdigit(text[5]) ? 1 : 0;
  count += (isdigit(text[6]) ? 1 : 0) + !isalpha(text[7]) * 2;
  count += isgreater(value, 1.0) - isless(value, 1.0);
  count += rules_is_ready(count);
  count += (isdigit(text[8]) && isalpha(text[9])) ? 2 : 3;
  count += rules_print("a", isdigit(text[10]));
  count -= isalnum(text[12]);
  count *= isblank(text[13]);
  count = (iscntrl(text[14]) < count) ? 7 : 8;
  count = (0 < isinf(value)) ? 5 : 6;
  count = rules_print("b", count += isxdigit(text[15]), 2);
  count = rules_count(isgraph(text[16])) + 1;
  count = rules_counts[0](isprint(text[17])) + 1;
  if (count + 1 > 2 && isdigit(text[11]) && -count < 3) {
    count = 4;
  }
  return count;
}
