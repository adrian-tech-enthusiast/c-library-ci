#ifndef COUNT_INT_OF_A_FUNCTION_H
#define COUNT_INT_OF_A_FUNCTION_H

#include <stddef.h>

/**
 * Fill some values. The place for the number is an int too.
 *
 * @param double *values
 *   The values.
 * @param size_t length
 *   How many they are.
 * @param int *row_count_out
 *   Receives the number of rows.
 */
void example_fill(double *values, size_t length, int *row_count_out);

#endif // COUNT_INT_OF_A_FUNCTION_H
