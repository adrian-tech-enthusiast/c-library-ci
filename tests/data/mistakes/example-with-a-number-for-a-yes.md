# A README whose example says 1 and 0 about a bool

```c
#include <stdbool.h>
#include <stdio.h>

/**
 * Tell whether a number is even.
 *
 * @param int number
 *   The number.
 *
 * @return bool
 *   1 if it is even, 0 if not.
 */
static bool is_even(int number) {
  return number % 2 == 0;
}

int main(void) {
  bool is_three_even = is_even(3);
  puts(is_three_even ? "yes" : "no");
  return 0;
}
```
