#ifndef EXAMPLE_H
#define EXAMPLE_H

#include <stddef.h>
#include <stdio.h>
#include <time.h>

/**
 * Colors.
 */
enum example_color {
  /**
   * Red.
   */
  EXAMPLE_RED,
  /**
   * Green.
   */
  EXAMPLE_GREEN
};

/**
 * With a hole.
 */
struct example_padded {
  /**
   * @var char mark.
   *   One.
   */
  char mark;
  /**
   * @var double value.
   *   Other.
   */
  double value;
};

/**
 * Owns a block.
 */
struct example_owner {
  /**
   * @var int *room.
   *   It.
   */
  int *room;
};

/**
 * Open end.
 */
struct example_flexible {
  /**
   * @var int count.
   *   How many.
   */
  int count;
  /**
   * @var int values[].
   *   They.
   */
  int values[];
};

/**
 * Change it.
 *
 * @param int *value
 *   It.
 *
 * @return int
 *   1.
 */
int example_change(int *value);

/**
 * Double a value.
 *
 * @param int value
 *   It.
 *
 * @return int
 *   Twice as much.
 */
int example_clean(int value);

#endif // EXAMPLE_H
