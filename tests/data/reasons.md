# Examples that end without a word

## A block that only frees what it has

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status != WORD_OK) {
    word_release(&word);
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A number that is a failure

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  if (word_read(&word) != WORD_OK) {
    return 1;
  }
  return 0;
}
```

## The last line chooses

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  word_release(&word);
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## What is printed is the result

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  }
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## What is printed says nothing about the status

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  printf("\n");
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A variable keeps the choice, the other way round

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  struct word *word = word_create();
  int exit_status = (word == NULL) ? EXIT_FAILURE : EXIT_SUCCESS;
  if (word != NULL) {
    printf("%s\n", word->text);
  }
  word_destroy(&word);
  return exit_status;
}
```

## A variable gets the failure in a block

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  int exit_status = EXIT_SUCCESS;
  if (status != WORD_OK) {
    exit_status = EXIT_FAILURE;
  }
  return exit_status;
}
```

## One bad value is good enough, and the others say nothing

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_LONG) {
    printf("It is long.\n");
  }
  return (status == WORD_OK || status == WORD_LONG) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The reason belongs to the call before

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
  status = word_write(&word);
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A loop ends with a bad value

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_next(&word);
  while (status == WORD_OK) {
    status = word_next(&word);
    printf("%s\n", word.text);
  }
  return (status == WORD_END) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A function prints its result, and hands the status on

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static enum word_status print_word(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  }
  return status;
}

int main(void) {
  enum word_status status = print_word();
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The same function decides at once

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static enum word_status print_word(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  }
  return status;
}

int main(void) {
  if (print_word() != WORD_OK) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## Only the second step says its reason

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
  }
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## One of two answers says nothing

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
  enum word_status status = word_write(&word);
  if (!is_done || status != WORD_OK) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A bool keeps the comparison

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  bool is_done = (status == WORD_OK);
  if (!is_done) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## An else

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  } else {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## The way out stands behind the good block

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
    return EXIT_SUCCESS;
  }
  return EXIT_FAILURE;
}
```

## Mistakes are counted, and not named

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  size_t mistakes = 0;
  for (size_t i = 0; i < 3; i++) {
    if (!word_is_right(i)) {
      mistakes++;
    }
  }
  return (mistakes == 0) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## A comparison is the exit code

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  return status != WORD_OK;
}
```

## Another function has the ways out

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static int run(void) {
  enum word_status status = word_read(&word);
  return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}

int main(void) {
  return run();
}
```

## A function ends the program itself

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

static void read_word(void) {
  if (word_read(&word) != WORD_OK) {
    exit(EXIT_FAILURE);
  }
}

int main(void) {
  read_word();
  return EXIT_SUCCESS;
}
```

## A call writes the answer through its address

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  struct word *word = NULL;
  word_create_at(&word);
  if (word == NULL) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A function gets stderr, and writes nothing there

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  if (word_log_to(stderr) != WORD_OK) {
    return -1;
  }
  return 0;
}
```

## The good block prints, and the way out comes later

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  }
  word_release(&word);
  if (status != WORD_OK) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## The same with a bool

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  bool is_done = word_load(&word);
  if (is_done) {
    printf("%s\n", word.text);
  }
  if (!is_done) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## The same with a count

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  size_t mistakes = word_count_mistakes(&word);
  if (mistakes == 0) {
    printf("Every word is right.\n");
  }
  return (mistakes > 0) ? EXIT_FAILURE : EXIT_SUCCESS;
}
```

## A loop goes on only after a good step, and the first step says nothing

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
  for (size_t i = 0; i < 3 && is_done; i++) {
    is_done = has_read(&word);
  }
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## Two steps in one line, and the first says nothing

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
  bool is_done = word_open(&word) && has_read(&word);
  return is_done ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The reason is that of another status

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status first = word_read(&word);
  enum word_status second = word_write(&word);
  if (first != WORD_OK) {
    fprintf(stderr, "Error: there is no word.\n");
  }
  return (first == WORD_OK && second == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## The result is printed, and a second question decides too

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  enum word_status status = word_read(&word);
  if (status == WORD_OK) {
    printf("%s\n", word.text);
  }
  size_t limit = 4;
  return (status == WORD_OK && limit > 3) ? EXIT_SUCCESS : EXIT_FAILURE;
}
```

## Only constants decide

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(void) {
  if (WORD_LIMIT < 3) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## Nobody looks at the words of the user

```c
#include <stdio.h>
#include <stdlib.h>
#include <word.h>

int main(int argc, char **argv) {
  if (argc != 2) {
    return EXIT_FAILURE;
  }
  return EXIT_SUCCESS;
}
```

## A part of a program

```c
static void stop(void) {
  exit(EXIT_FAILURE);
}
```
