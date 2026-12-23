/**
 * The macro that the check refuses.
 */
#define _GNU_SOURCE
#include "../include/example.h"

/**
 * Twice a value.
 */
#define EXAMPLE_TWICE(value) (2 * (value))

/**
 * Do much at once.
 *
 * @param struct example_list *list
 *   A list.
 * @param char *text
 *   A text.
 * @param int count
 *   A number.
 *
 * @return int
 *   A number.
 */
static int example_do_much(struct example_list *list, char *text, int count) {
  int total = example_sum(example_count(list), count);
  total = example_sum(total,
    count);
  total += count++;
  list->values[count--] = 3;
  *text++ = 'a';
  while ((count = example_next(list)) != 0) {
    total++;
  }
  if (!list->is_ready[2] && !example_is_empty(list)) {
    goto end;
  }
  list->values = realloc(list->values, 20);
  char *copy = strdup(text);
  int *zeros = calloc(4, 4);
  total = 1; count = 2;
  if (count > 1) { total = 2; }
  if (count > 2)
    total = 3;
  total = count > 1 ? 2 : count > 0 ? 1 : 0;
  if (total > 1 && count > 1 && copy != NULL || zeros != NULL) {
    fprintf(stderr, "no copy\n");
  }
  int pairs[] = {1, 2,
    3};
  for (int i = 0; i < 2; i++) {
    while (count > 0) {
      if (total > 0) {
        do {
          count--;
        } while (count > 3);
      }
    }
  }
  return total;
}

/**
 * Do too much for one function.
 */
static void example_do_too_much(void) {
  example_step(1);
  example_step(2);
  example_step(3);
  example_step(4);
  example_step(5);
  example_step(6);
  example_step(7);
  example_step(8);
  example_step(9);
  example_step(10);
  example_step(11);
  example_step(12);
  example_step(13);
  example_step(14);
  example_step(15);
  example_step(16);
  example_step(17);
  example_step(18);
  example_step(19);
  example_step(20);
  example_step(21);
  example_step(22);
  example_step(23);
  example_step(24);
  example_step(25);
  example_step(26);
  example_step(27);
  example_step(28);
  example_step(29);
  example_step(30);
  example_step(31);
  example_step(32);
  example_step(33);
  example_step(34);
  example_step(35);
  example_step(36);
  example_step(37);
  example_step(38);
  example_step(39);
  example_step(40);
  example_step(41);
  example_step(42);
  example_step(43);
  example_step(44);
  example_step(45);
  example_step(46);
  example_step(47);
  example_step(48);
  example_step(49);
  example_step(50);
  example_step(51);
}

/**
 * Tell whether four numbers are all positive.
 *
 * @param const int *numbers
 *   The four numbers.
 *
 * @return int
 *   1 when they are, otherwise 0.
 */
static int example_all_positive(const int *numbers) {
  if (numbers[0] > 0 && numbers[1] > 0 && numbers[2] > 0 && numbers[3] > 0) {
    return 1;
  }
  return 0;
}

/**
 * Add the pairs of a table, the way the rules ask.
 *
 * @param size_t (*next)(void *)
 *   Gives the next number.
 * @param int *values
 *   Four values.
 *
 * @return int
 *   The sum.
 */
static int example_add_pairs(size_t (*next)(void *), int *values) {
  const int pairs[][2] = {
    {1, 2},   // The first pair.
    {3, 4}
  };
  int total = (int)UINT64_C(0);
  for (size_t i = 0, j = 1; i < 2; i++, j--) {
    total += pairs[i][j];
    values[i]++;
    (*values)--;
  }
  switch (total) {
    case 1:
      total = 2;
      break;
    default:
      total = 3;
  }
  if (!example_all_positive(values)) {
    fprintf(stderr, "Error: a value isn't positive.\n");
    return 1;
  }
  int *more_values = realloc(values, 20);
  return more_values == NULL ? 1 : 0;
}
