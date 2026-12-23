#include <stddef.h>
#include <sys/stat.h>
#include "wrong_forms.h"

#define FIRST_LIMIT 010
#define SECOND_LIMIT \
  30ul
#define PACKED __attribute__((packed))
#define THIRD_LIMIT 0x1Fu // __attribute__ in a note, and 010
#define FOURTH_TEXT "volatile 010 3ul"
#if FIRST_LIMIT > 010
#elif FIRST_LIMIT < 007
#endif

// What passes, although it looks like one of the forms below.
_Static_assert(sizeof(int) == 4 && sizeof(char) == 1, "an int has 4 bytes, and a char 1");
enum color {RED = 1, GREEN = 2, BLUE};
static const int numbers[3] = {1, 2, 3};
static const struct point origin = {.x = 0, .y = 0};
static int (*const steps[2])(int, int) = {first_step, second_step};

/** {@inheritdoc} */
int allowed_forms(int first, int second) {
  double half = 0.5 + 1.5f + 1e3 + 0x1Fp3 + .25;
  unsigned long mask = 0x1FUL + 0 + 0U + 3UL + 0x0f + 0xFL;
  int answer = (is_right(first, second) == 1) ? first : 0;
  answer = first && second;
  answer = steps[1](first, second);
  answer = (first + 1) * (second + 2);
  answer = numbers[1] * (second + 2);
  answer = 3 * (second + 2);
  answer = (first) * (second + 2);
  answer = first_step(first, second) * (second - 2);
  answer = sizeof(int) * (second + 1);
  answer = sizeof(struct pair) * (second + 1);
  answer = sizeof(uint8_t) * (second + 1);
  answer = sizeof(int *) * (second + 1);
  answer = _Alignof(int) * (second + 1);
  answer = *(int *)find_place(first + 1);
  answer = *(int *)(find_place(first + 1));
  answer = *(find_place(first + 1));
  answer = _Generic(first, int: 1, default: 2);
  struct point place = (struct point){.x = first, .y = second};
  int row[2] = {[0] = first, [1] = second};
  mkdir("folder", 0775);
  (void)half;
  for (int i = 0; i < 3 && i < first; i++) {
    answer += i;
  }
  for (answer = 0; answer < 3; answer = answer + 1) {
    // statements.sh reports the next ones.
    if (first = 3) {
      break;
    } else if (first = 4) {
      break;
    } else if (first == 5) first = 6;
  }
  while ((first = first_step(first, second)) != 3) {
    break;
  }
  for (;;) {
    break;
  }
  while (first == 1) {
    first = 0;
  }
  if (first == 1) {
    answer = 1;
  } else if (first == 2) {
    answer = 2;
  } else {
    // Any other step changes nothing.
  }
  switch (first) {
    case RED || BLUE:
      return first && second;
    default:
      return (first > 3) ? first : second;
  }
}

/** {@inheritdoc} */
int wrong_forms(int *values, int first, int second) {
  first = *(values + first);
  *(values + 1) = 3;
  first = 2 * *(values - 1);
  first = (int)*(values + 1);
  first = (size_t)*(values + 1);
  first = (const struct point *)*(values + first);
  return *(1 + values);
  first = sizeof *(values + 1);
  first = *(const int *)(values + 4);
  first = *(int *)(void *)(values + 4);
  first > 3 ? first_step(first, 1) : second_step(first, 1);
  first > 3 && first_step(first, 1);
  first > 3 || first_step(first, 1);
  first_step(first, 1), second_step(first, 1);
  first = 1, second = 2;
  first = (first_step(first, 1), 3);
  return first_step(first, 1), 3;
  if (first_step(first, 1), first == 3) {
    first = values[first_step(first, 1), 2];
  }
  for (first = 0, second = 0; first < 3; first++, second++) {
    for (int i = 0, j = 0; i < j; i++) {
      break;
    }
    for (first = second = 0; first < 3; first++) {
      break;
    }
  }
  first = second = 0;
  first += second -= 1;
  int third = first = 3;
  return first = 3;
  first_step(first = 3, 1);
  first = (second = 3) + 1;
  first = values[second = 1];
  switch (first = 3) {
    default:
      break;
  }
  int fourth = 1, fifth = 2;
  int sixth, *seventh;
  const struct point eighth = {.x = 1}, ninth = {.x = 2};
  point_type tenth, eleventh;
  point_type *twelfth, thirteenth;
  int (*run)(int, int), other;
  while (1) {
    break;
  }
  while (true) {
    break;
  }
  do {
    first = 3;
  } while (1);
  if (first == 1) {
    first = 2;
  } else if (first == 2) {
    first = 3;
  }
  if (first == 1) {
    first = 2;
  } else if (first == 2) {
    first = 3;
  } else if (first == 3) {
    first = 4;
  }
  volatile int fourteenth = 0;
  register int fifteenth = 0;
  union either sixteenth;
  int *restrict seventeenth = values;
  __typeof__(first) eighteenth = 3;
  __asm__("nop");
  __extension__ int nineteenth = __builtin_popcount(3);
  first = 010;
  first = 00;
  first = mkdir("folder", 0775) + 0775;
  first = 3u + 3l + 3ul + 3Ul + 0x1Fu;
  half = 1.5l;
  return first;
}

struct pair {
  int first, second;
} one_pair, other_pair;
static int fourth_count, fifth_count = 3;
static int __attribute__((unused)) sixth_count = 010;
