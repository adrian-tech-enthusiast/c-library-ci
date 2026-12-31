#ifndef PUBLIC_INT_H
#define PUBLIC_INT_H

#include <stdbool.h>
#include <stddef.h>

/**
 * Tell whether a number is large. A bool is right.
 *
 * @param int number
 *   A number.
 *
 * @return bool
 *   true when it is.
 */
bool example_is_large(int number);

/**
 * Count the digits. A size_t is right.
 *
 * @param int number
 *   A number.
 *
 * @return size_t
 *   Their number.
 */
size_t example_count_digits(int number);

/**
 * Save a number. This int says nothing about its 0.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   0 on success.
 */
int example_save(int number);

#endif // PUBLIC_INT_H
