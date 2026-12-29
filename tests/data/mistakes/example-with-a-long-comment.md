# A README whose example has a long line in a comment

```c
#include <stdio.h>

// Tell whether a number is even, which means that nothing is left over when somebody divides it by two.
static int check_number(int number) {
  return number % 2 == 0;
}

int main(void) {
  int is_even = check_number(3);
  printf("%d\n", is_even);
  return 0;
}
```
