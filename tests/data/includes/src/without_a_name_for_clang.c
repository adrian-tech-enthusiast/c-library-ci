/* The same, and only clang needs it. */
#include "half.h"
#include "whole.h"
void copy_half_with_clang(void);
void copy_half_with_clang(void) {
#ifdef __clang__
  first_half = second_half;
#endif
}
