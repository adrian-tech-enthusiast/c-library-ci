int run_with(int (*function)(int), int number);
int add_twice(int number);

/**
 * Put a function inside a function, which gcc runs from the stack.
 */
int add_twice(int number) {
  __extension__ int add_number(int other) {
    return other + number;
  }
  return run_with(add_number, number);
}

/**
 * Call a function.
 */
int run_with(int (*function)(int), int number) {
  return function(number);
}
