/**
 * @file more_wrong_style.h
 * @brief A header with another guard than the one its name asks for.
 *
 *Its first line of code is right.
 */

#ifndef WRONG_STYLE_H
#define MORE_WRONG_STYLE_HH
#include <stddef.h>
#include "missing.h"
#ifdef MORE_WRONG_STYLE_H
#endif

/**
 * A box.
 */
struct wrong_box {

  /**
   * The first number.
   *
   * @var int first.
   */
  int first;

  /**
   * The second number.
   *
   * @var int second.
   */
  int  second;
};

/**
 * Open it.
 *
 * @param int first
 *   The first.
 * @param int second
 *   The second.
 */
void more_open(int second, int first);
int more_undocumented(int first);

#ifndef OTHER_NAME_H_
#endif
#ifndef OTHER_HEADERS
#endif
#endif // MORE_WRONG_STYLE_H
// The end.
