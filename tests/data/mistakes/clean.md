# A README whose example has right comments

```c
#include <stdio.h>

/**
 * Tell whether a number is even.
 */
static int is_even(int number) {
  return number % 2 == 0;
}

/** The number to start with. */
static int get_start(void) {
  return 3;
}

/**
 * The largest number: an example may say it this way too.
 *
 * @return int
 *   The number.
 */
static int get_largest(void) {
  return 9;
}

/**
 * Print a number.
 *
 * @param int number
 *   The number.
 */
static void print_number(int number) {
  printf("%d\n", number);
}

/**
 * Add two numbers.
 *
 * @param int first
 *   The first one.
 * @param int second
 *   The second one.
 *
 * @return int
 *   Their sum.
 */
static int add(int first, int second) {
  return first + second;
}

int main(void) {
  int start = get_start();
  int largest = get_largest();
  int sum = add(start, largest);
  if (is_even(sum)) {
    print_number(sum);
  }
  return 0;
}
```
