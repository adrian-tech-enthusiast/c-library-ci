/**
 * @file marks_in_a_comment.c
 * @brief Hold comments with marks.
 */

#include <stddef.h>

/**
 * **Bold** at the start.
 */
#define FIRST 1

/**
 * Text (**bold**) in brackets.
 *
 * - **A point.** It goes on, and the bold text
 *   **of this line goes on
 *   until here.**
 * - **`errno`** has both.
 */
#define SECOND 2

/**
 * Go on: **only one
 * line** has the start.
 */
#define THIRD 3

/**
 * Right: the generator xoshiro256** and 2**3, a struct word **words, a size_t **sizes, an
 * int **x, a FILE **file and void **y.
 *
 * @var char **texts
 *   Right: "**" and ** alone, and /src/**.
 */
#define FOURTH 4

/**
 * Count.
 *
 * @param int value
 *   A value.
 *
 * @return int
 *   A number.
 */
int count(int value) {
  int twice = 2 * value; // Not `value` alone.

  // It is a pointer: const char **const *names, and const struct word **words.
  // Here it's **not** one.
  const char *text = "**bold** and `code`";
  char mark = '`';
  return twice + text[0] + mark;
}
