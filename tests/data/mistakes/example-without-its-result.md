# A README whose example leaves the @return out

```c
#include <stdio.h>

/**
 * Tell whether a number is even.
 *
 * @param int number
 *   The number.
 */
static int check_number(int number) {
  return number % 2 == 0;
}

int main(void) {
  int is_even = check_number(3);
  printf("%d\n", is_even);
  return 0;
}
```
