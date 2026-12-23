#include <stddef.h>

/**
 * Some numbers.
 */
struct number_list {
  const int *numbers;
  int count;
};

/**
 * Read one number.
 */
static int number_at(const struct number_list *list, int index) {
  return list->numbers[index];
}

/**
 * Copy the count of a list and forget its numbers. At -O0 the analyzer doesn't
 * see that number_at() then reads from NULL.
 */
int list_sum(const struct number_list *list);
int list_sum(const struct number_list *list) {
  struct number_list copy = {NULL, 0};
  if (list != NULL) {
    copy.count = list->count;
  }
  int sum = 0;
  for (int i = 0; i < 4; i++) {
    sum += number_at(&copy, i);
  }
  return sum;
}
