#ifndef COUNT_INT_H
#define COUNT_INT_H

#include <stddef.h>

/**
 * A table. The first field is right, and the second one could be below 0.
 */
struct example_table {
  /** The number of rows. */
  size_t row_count;
  /** The number of columns. */
  int column_count;
  /** The color, which counts nothing. */
  int color;
};

#endif // COUNT_INT_H
