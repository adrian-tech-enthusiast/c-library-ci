/* The same, and only gcc needs it. */
#include "half.h"
#include "whole.h"
void copy_half_with_gcc(void);
void copy_half_with_gcc(void) {
#ifndef __clang__
  first_half = second_half;
#endif
}
