/**
 * @file empty_lines.c
 * @brief Comments with and without an empty line above them.
 */

#include <stddef.h>


/** {@inheritdoc} */
int count_marks(const char *text) {
  // At the start of the function: right.
  int count = 0;
  // Behind a statement.
  for (size_t i = 0; text[i] != '\0'; i++) {
    // At the start of a block: right.
    count += (text[i] == '#');
  }
  // Behind a block. The second line of
  // a comment is right.
  const int limits[] = {
    // In a list: right, here
    10,
    // and here.
    20,
  };

  // With an empty line: right.
  if (count > limits[1]) {
    return limits[1]; // At the end of a line: right.
    // Behind a statement with a note.
  }

  if (count == 7) {

    count = 8;

  }

  // Between two parts of one statement: right.
  return (count > limits[0]) ||
    // The second part.
    (count < 0);
}

/**
 * The first field has no empty line above its comment.
 */
struct count {
  /**
   * The number.
   *
   * @var int number.
   */
  int number;

  /**
   * The largest one.
   *
   * @var int largest.
   */
  int largest;
};

/**
 * The first field has one: right.
 */
struct counts {

  /**
   * The first count.
   *
   * @var struct count first.
   */
  struct count first;
};

/**
 * Values without comments need no empty line.
 */
enum mark {
  MARK_NONE,
  MARK_HASH,
};
