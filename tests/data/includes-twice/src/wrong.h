/* The guard of a header is an #if too, and its lines are of one branch. */
#ifndef WRONG_H
#define WRONG_H

#include <limits.h>
#include <float.h>
#include <limits.h>

extern const int planted_digits[CHAR_BIT + DBL_DIG];

#endif // WRONG_H
