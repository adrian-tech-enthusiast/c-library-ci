# Examples that say why they end

## The block prints

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## The block prints inside another block

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    if (word.line > 0) {
      fprintf(stderr, "Error in the line %d.\n", word.line);
    }
    return 1;
  }
  return 0;
}
```

## The block calls a function that prints

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static void print_reason(enum word_status status) {
  printf("Error: %s\n", word_status_text(status));
}

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    print_reason(status);
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## An if before the last line says it

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  word_release(&word);
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## An else before the last line says it

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  } else {
    fprintf(stderr, "Error: there is no word.\n");
  }
  word_release(&word);
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## An else behind two ifs says it

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  } else if (status == WORD_LONG) {
    word_release(&word);
  } else {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The bad value has a name, and its own if

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_next(&word);
  while (status == WORD_OK) {
    printf("%s\n", word.text);
    status = word_next(&word);
  }
  if (status == WORD_FAILED) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return (status == WORD_END) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A switch says it

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  switch (status) {
    case WORD_OK:
      break;
    default:
      fprintf(stderr, "Error: there is no word.\n");
  }
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The result names the reason itself

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  struct word_result result = word_check(&word);
  printf("%s\n", result.text);
  return result.is_right ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A variable keeps the choice, and the object goes before the end

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  struct word *word = word_create();
  if (word == NULL) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  int exit_status = (word == NULL) ? EXIT_FAILURE : EXIT_SUCCESS;
  word_destroy(&word);
  return exit_status;
}
```

## A bool keeps the comparison

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  bool is_done = (status == WORD_OK || status == WORD_LONG);
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A function says the reason itself

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

int main(void) {
  bool is_done = has_read(&word);
  word_release(&word);
  if (!is_done) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A function is asked at once, and calls the one that says it

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

static bool has_two(void) {
  return has_read(&first) && has_read(&second);
}

int main(void) {
  if (!has_two() || !has_read(&third)) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A function says the reason and gives the exit code

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static int report(void) {
  perror("words.txt");
  return EXIT_FAILURE;
}

int main(void) {
  if (word_read(&word) != WORD_OK) {
    return report();
  }
  return EXIT_SUCCESS;
}
```

## Tests have printed their failures

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  size_t failures = 0;
  failures += unit_test_size("count", word_count(), 2);
  failures += unit_test_text("text", word_text(), "two");
  if (failures > 0) {
    return EXIT_FAILURE;
  }
  return (failures == 0) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## Mistakes are counted where they are named

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  size_t mistakes = 0;
  for (size_t i = 0; i < 3; i++) {
    if (!word_is_right(i)) {
      printf("The word %zu is wrong.\n", i);
      mistakes++;
    }
  }
  return mistakes > 0;
}
```

## A helper hands its status to the caller

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static enum word_status read_two(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    return status;
  }
  return word_read(&word);
}

static int compare(const void *first, const void *second) {
  if (first == second) {
    return 1;
  }
  return 0;
}

int main(void) {
  enum word_status status = read_two();
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A program of a library prints its own mistakes

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  int exit_code = console_run(console, argc, argv);
  console_destroy(&console);
  return exit_code;
}
```

## Two values are looked at together

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  int limit = 20;
  if (status != WORD_OK || word.length > 9) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return (status == WORD_OK && word.length <= 9 && (size_t)limit < (size_t)sizeof(text)) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A field has the name of the variable, and a comparison

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

int main(void) {
  bool is_done = has_read(word);
  other->is_done = (other->length > 0);
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A field has the name of the variable, and another answer

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

int main(void) {
  bool is_done = has_read(&word);
  word.is_done = word_finish(&word);
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A bool keeps the answer of a call

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  bool is_done = (word_read(&word) == WORD_OK);
  if (!is_done) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A bool is true for a failure

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  bool has_failed = word_fails(&word);
  if (has_failed) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return has_failed ? EXIT_FAILURE : EXIT_SUCCESS;
}
```

## A loop prints each status, and ends with the first bad one

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  for (size_t i = 0; i < 3; i++) {
    enum word_status status = word_check(i);
    printf("%zu: %s\n", i, word_status_text(status));
    if (status != WORD_OK) {
      return EXIT_FAILURE;
    }
  }
  return EXIT_SUCCESS;
}
```

## The second step comes only after a good first one

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

int main(void) {
  bool is_done = word_open(&word);
  if (is_done) {
    is_done = has_read(&word);
    if (!is_done) {
      return EXIT_FAILURE;
    }
  }
  return EXIT_SUCCESS;
}
```

## An else behind a function that says the reason

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static bool has_read(struct word *word_out) {
  enum word_status status = word_read(word_out);
  if (status != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return status == WORD_OK;
}

int main(void) {
  bool is_done = has_read(&word);
  if (is_done) {
    word_release(&word);
  } else {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A choice between two exit codes that are no failure

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  size_t count = word_count();
  return (count == 0) ? WORD_NONE : EXIT_SUCCESS;
}
```

## A variable begins with the failure

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  int exit_status = EXIT_FAILURE;
  if (status == WORD_OK) {
    exit_status = EXIT_SUCCESS;
  } else {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return exit_status;
}
```

## The last statement prints and fails

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    return EXIT_SUCCESS;
  }
  fprintf(stderr, "Error: there is no word.\n");
  return EXIT_FAILURE;
}
```

## A part of a program

```c
static void stop(void) {
  exit(EXIT_FAILURE);
}
```
