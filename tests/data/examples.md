# The examples of a README

A block in another language has forms of its own:

```bash
if [ $COUNT == 1 ]; then echo "one"; fi
```

The first example is right, also without doc comments:

```c
#include <example.h>
#include <stdio.h>

// A note above a function is enough here.
static int is_small(int value) {
  return value < 10;
}

/** And so is a short one like this. */
struct example_pair {
  int first;
  int second;
};

int main(void) {
  int sum = 0;
  int status = example_add(1, 2, &sum);

  // It is refused only when the sum is too large.
  if (status != 0) {
    return 1;
  }
  printf("%d\n", sum);
  return 0;
}
```

- The second one stands in a list, and its spaces aren't part of it:

  ```c
  int is_ready = 1;
  if (is_ready) {
      printf("%d\n", example_sum(1, 2));
  }
  ```

  ```c
  int main(void) {
    int count = 3;
    // A step starts here.
    int is_full = count == 3;
    const int sizes[] = {
      1,
      2
    };
    struct example_pair pair = {1, 2};
    return is_full ? sizes[0] : (int) sizeof count;

  }
  ```

1. In this list, three spaces stand in front of the code. The example is right:

   ```c
   struct example_pair pair = {.first = 1, .second = 2};
   printf("%d\n", pair.first);
   ```

A bracket on its own is only wrong in its own block:

```c
int main(void) {
  if (example_is_ready() != 0) {
```

And the last block never ends:

```C
int first = 1; int second = 2;
