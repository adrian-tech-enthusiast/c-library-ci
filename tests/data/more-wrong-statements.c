#define MORE_SUM( \
  a, b) ((a) + (b))
#define _DEFAULT_SOURCE
 # define _BSD_SOURCE 1
#define _XOPEN_SOURCE 700
#define _GNU_SOURCE_IS_LEFT_OUT 1
#include "../include/example.h"

/* The values of a list, and what stands beside a brace. */
enum more_color {MORE_RED,
  MORE_BLUE};
static const char *more_names[] = {
  "goto end;", "a = b++, c",
  "one name",
  "a name that goes \
over the end of its line", "x",
};
static const struct more_pair more_pairs[] = {
  {1, 2}, {3,
    4},
  {5, (int)sizeof(int[2])},
};
static const int more_sums[] = {
  MORE_SUM(1,
    2), 3,
};
static const int more_last[] = {
  1,
  2
    + 3,
};
static const int more_split[] = {1, 2}
  ;
static const int more_values[] = MORE_VALUES({1, 2});
static const int more_old[2][2] = {[0] {1, 2}};
extern size_t (*more_next)(void *, size_t);
struct more_pair { int first;
  int second;
};

/* The functions that are left out, and calls inside calls. */
static int more_calls(char *text, struct more_list *list) {
  gets(text);
  char *word = strtok(text, " ");
  gcvt(1.5, 3, text);
  char *part = strndup(text, 3);
  srandom(3);
  long number = random();
  int status = access(text, 0);
  more_first(more_second(more_third(1)), sizeof(int), more_fourth);
  more_first(INT8_C(1), UINT16_C(2), INT32_C(3), UINT64_C(4), INTMAX_C(5));
  more_first((int (*)[2])list);
  more_first(more_second(*text));
  more_first((int[]){more_second(1), 2}, list->next(list));
  list->items[2].text = realloc(list->items[2].text, more_size(2));
  list->items[1].text = realloc(list->items[2].text, 3);
  word = realloc(part, 3);
  more_first(part, realloc(part, 3));
  calloc = 2;
  return more_first(status) + (int)number;
}
static struct more_pair more_get_pair(void) {
  return (struct more_pair){1, 2};
}

/* Bodies without braces, and lines with two statements. */
static int more_bodies(int count) {
  if (count == 1) {
    count = 2;
  } else
    count = 3;
  if (count == 2) {
    count = 3;
  } else if (count == 3) {
    count = 4;
  } else
  if (count == 4) {
    count = 5;
  }
  do
    count--;
  while (count > 9);
  do {
    count++;
  } while (count < 5);
  do {
    count++;
  } while (count < 4)
  ;
  for (int i = 0; i < 3; i++)
    count += i;
  for (;;)
  if (count > 4) {
    count = 5;
  }
  count++;
  while (count > 4)
    count = 3;
  while (count > 3) count = 2;
  switch (count)
  default:
    count = 4;
  switch (count) {
    case 1: count = 2; break;
    case 2: count++;
    default: count--;
  }
  switch (count) {
    case 1: {
      count = 2;
    } default:
      count = 3;
  }
  count = 1;;
  if (count > 2) {}
  if (count > 3) { count = 1; } else { count = 2; }
  count = 1; count = 2; count = 3;
  return count;
}

/* A step that is more than a statement. */
static int more_steps(int *values, char *text, struct more_list *list) {
  int i = 0;
  ++i;
  list->items[i + 1].count--;
  (*list).count++;
  values[i++] = 2;
  i++, i--;
  ++values[i++];
  *++text = 'b';
  while (*text++ == 'c') {
    i = 1;
  }
  for (i = 0, list->count++; i < 3; i++, values[i]--) {
    i = 2;
  }
  for (i = 0; i++ < 3; i++) {
    i = 2;
  }
  for (i = 0; i < 3; values[i++] = 2) {
    i = 2;
  }
  for (i = 0; i < 3; values[more_first(i, 1)]++) {
    i = 2;
  }
  for (;;) {
    i = values[2] - -1;
  }
  return i++;
}

/* Conditions. */
static int more_conditions(int first, struct more_list *list) {
  if (first = 2) {
    first += 1;
  }
  while (first == 3 || (first -= 1) > 2) {
    first = first <= 2 ? 1 : 2;
  }
  if (!first) {
    first = !(first == 2);
  }
  if (!list->items[1].next.count) {
    first = 1;
  }
  if (!list->is_ready(2) || !more_calls("a", list) || !more_ready[2](1)) {
    first = 2;
  }
  if (!more_list.is_ready(2) || first > 1 || first > 2 || first > 3) {
    first = 3;
  }
  return first > 1 ? first > 2 ? 1 : 2 : first > 3 ? 3 : 4;
}

/* Four tests: in a function that only answers, and in two that do more. */
static int more_is_near(int first, int second) {
  if (first == second && first > 1 && second > 1 && first < 9) {
    return 1;
  }
  return 0;
}
static int more_is_far(int first, int second) {
  if (first == second && first > 1 && second > 1 && first < 9) {
    return 1;
  } else {
    return 0;
  }
}
static int more_is_there(int first, int second) {
  int is_there = first == second && first > 1 && second > 1 && first < 9;
  return is_there;
}

/* A block inside an argument: its commas end no value of a list. */
static void more_block(int first, int second) {
  MORE_RUN({
    first = 1; first = 2,
    second = 3; });
}
static int more_is_between(int first, int second) {
  if (first == 1) {
    return 0;
  }
  if (first == second && first > 1 && second > 1 && first < 9) {
    return 1;
  }
  return 0;
}
static void more_is_nothing(int first) {
  if (first > 1 && first > 2 && first > 3 && first > 4) {
  }
}

/* A statement over several lines, with a note beside a part and without. */
static int more_lines(int first, int second) {
  int sum = first + // The first part.
    second;
  sum = first
    + second;
  if (first > 1
    && second > 1) {
    sum = 2;
  }
  more_first(sum, /* the last one */
    second);
  /* A note that ends
  beside the statement. */ sum = first
    + second;
  for (sum = 0;
    sum < 3; sum++) {
    first = 1;
  }
  int numbers[2][2] = {{1,
    2}, {3, 4}};
  return sum
#if MORE_NUMBERS
    + numbers[1][1]
#endif
    + 1;
}

/* Messages: the first two are wrong. */
static void more_messages(const char *name) {
  fprintf(stderr, "no name\n");
  fprintf(stderr, "error: no name\n");
  fprintf(stderr, "%s: no name\n", name);
  fprintf(stderr, "  %s\n", name);
  fprintf(stderr, name);
  fprintf(stdout, "a name\n");
}

/* Fifty lines of code between the lines of the braces, with a note and an empty
   line, and three blocks: allowed. */
static int more_fifty_lines(int count) {
  // A note is no line of code.
  if (count > 1) {

    while (count > 2) {
      if (count > 3) {
        more_step(1);
      }
    }
  }
  more_step(2);
  more_step(3);
  more_step(4);
  more_step(5);
  more_step(6);
  more_step(7);
  more_step(8);
  more_step(9);
  more_step(10);
  more_step(11);
  more_step(12);
  more_step(13);
  more_step(14);
  more_step(15);
  more_step(16);
  more_step(17);
  more_step(18);
  more_step(19);
  more_step(20);
  more_step(21);
  more_step(22);
  more_step(23);
  more_step(24);
  more_step(25);
  more_step(26);
  more_step(27);
  more_step(28);
  more_step(29);
  more_step(30);
  more_step(31);
  more_step(32);
  more_step(33);
  more_step(34);
  more_step(35);
  more_step(36);
  more_step(37);
  more_step(38);
  more_step(39);
  more_step(40);
  more_step(41);
  more_step(42);
  more_step(43);
  more_step(44);
  return 0; }

/* A list of more than fifty lines is no function. */
static const int *more_long_list = (const int[]){
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  37,
  38,
  39,
  40,
  41,
  42,
  43,
  44,
  45,
  46,
  47,
  48,
  49,
  50,
  51,
  52,
  53,
};

/* A shift that is an assignment too. */
static int more_shifts(int first) {
  if (first <<= 1) {
    first = 4;
  }
  while (first >>= 1) {
    first = 0;
  }
  return first;
}
