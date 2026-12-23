# libexample

| **Language** | **Coverage** |
|---|---|
| ![C11](.github/language.svg) | [![coverage](.github/coverage.svg)](https://github.com/adrian-tech-enthusiast/c-library-ci/actions/workflows/self-test.yml) |

The library that the self-test of [c-library-ci](../README.md) changes, one fault at a time.
It repeats a text and adds two numbers.

## Example

```c
#include <stdio.h>
#include <stdlib.h>
#include <example.h>

int main(void) {
  char *text = example_repeat("hello ", 2);
  if (text == NULL) {
    return EXIT_FAILURE;
  }
  printf("%s\n", text);
  free(text);
  return EXIT_SUCCESS;
}
```

`example_add()` says whether the sum fits:

```c
int sum = 0;
int status = example_add(2, 3, &sum);
```
