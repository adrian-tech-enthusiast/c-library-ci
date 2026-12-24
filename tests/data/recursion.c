/**
 * Get a factorial.
 *
 * @param int number
 *   The number.
 *
 * @return int
 *   The factorial.
 */
static int example_factorial(int number) {
  if (number < 2) {
    return 1;
  }
  int smaller = example_factorial(number - 1);
  return number * smaller;
}

