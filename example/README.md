# libexample

| **Language** | **Coverage** |
|---|---|
| ![C11](.github/language.svg) | [![coverage](.github/coverage.svg)](https://github.com/adrian-tech-enthusiast/c-library-ci/actions/workflows/self-test.yml) |

The library that the self-test of [c-library-ci](../README.md) changes, one fault at a time.
It repeats a text and adds two numbers.

## How it is built

Each file in `src/` is one part:

- `example.c` has both functions. Neither needs the other.

`example_repeat()` looks first whether the result has a size. Then it asks for the memory, and
copies the text as often as the caller wants.

## Example

```c
#include <stdio.h>
#include <stdlib.h>
#include <example.h>

int main(void) {
  char *text = example_repeat("hello ", 2);
  if (text == NULL) {
    fprintf(stderr, "Error: there is no memory for the text.\n");
    return EXIT_FAILURE;
  }
  printf("[%s]\n", text);
  free(text);
  return EXIT_SUCCESS;
}
```

It prints:

```text
[hello hello ]
```

`example_add()` says whether the sum fits:

```c
int sum = 0;
int status = example_add(2, 3, &sum);
```

## Installation

Each release of c-library-ci has the built library too, as `libexample.so.2` and `libexample.a`. It
shows what a release of a library gets, and nobody needs to install it.

## Contributing

Bug reports and pull requests are welcome in [c-library-ci](../README.md#contributing). What you
send in for the library comes under Apache-2.0 too, as section 5 of the license says.

## License

[Apache License 2.0](LICENSE). You may use, change and pass on the library, also in a program that
is closed or sold. The license, the copyright lines and [NOTICE](NOTICE) have to stay with it, and a
file that you change has to say so.

To credit the library, name it with its author and its address:

> libexample by Adrián Morelos,
> https://github.com/adrian-tech-enthusiast/c-library-ci/tree/main/example#libexample

[CITATION.cff](CITATION.cff) has the same for a program that writes a list of references.
