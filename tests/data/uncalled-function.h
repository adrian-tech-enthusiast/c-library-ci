/**
 * Double a number.
 *
 * @param int number
 *   The number.
 *
 * @return int
 *   Twice the number.
 */
static inline int example_twice(int number) {
  return 2 * number;
}

/**
 * Give a number back.
 *
 * @param int number
 *   The number.
 *
 * @return int
 *   The same number.
 */
int example_one(int number);

/**
 * Add two numbers whose sum may not fit.
 *
 * @param int first
 *   The first number.
 * @param int second
 *   The second number.
 * @param int *sum
 *   Receives the sum.
 *
 * @return int
 *   0 on success, otherwise 1.
 */
