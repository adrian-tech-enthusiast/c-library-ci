#include "../include/example.h"

/**
 * Hold a list of numbers.
 */
struct example_list {

  /**
   * The numbers.
   *
   * @var int *numbers.
   */
  int *numbers;

  /**
   * How many there are.
   *
   * @var size_t count.
   */
  size_t count;
};

/**
 * Give a number of a list, which the caller changes.
 *
 * @param struct example_list *list
 *   The list.
 * @param size_t index
 *   Its place, below the count.
 *
 * @return int*
 *   The number.
 */
static int* find_number(struct example_list *list, size_t index) {
  return &list->numbers[index];
}

/**
 * Set each number of a list.
 *
 * @param struct example_list *list
 *   The list.
 * @param int number
 *   The number.
 *
 * @return int
 *   The first number.
 */
int example_set_numbers(struct example_list *list, int number);

/** {@inheritdoc} */
int example_set_numbers(struct example_list *list, int number) {
  for (size_t i = 0; i < list->count; i++) {
    int *place = find_number(list, i);
    *place = number;
  }
  const int *first = list->numbers;
  return *first;
}

/**
 * Add up the numbers of a list.
 *
 * @param const struct example_list *list
 *   The list.
 *
 * @return int
 *   The sum.
 */
int example_sum_numbers(const struct example_list *list);

/** {@inheritdoc} */
int example_sum_numbers(const struct example_list *list) {
  int sum = 0;
  for (size_t i = 0; i < list->count; i++) {
    sum += list->numbers[i];
  }
  return sum;
}

/**
 * Add up some numbers.
 *
 * @param const int *numbers
 *   The numbers.
 * @param size_t count
 *   How many there are.
 *
 * @return int
 *   The sum.
 */
int example_sum_some_numbers(const int *numbers, size_t count);

/** {@inheritdoc} */
int example_sum_some_numbers(const int *numbers, size_t count) {
  int sum = 0;
  for (size_t i = 0; i < count; i++) {
    sum += numbers[i];
  }
  return sum;
}
