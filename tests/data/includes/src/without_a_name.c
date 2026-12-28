/* No name of whole.h stands here, but the compiler has to know how large the struct is. */
#include "half.h"
#include "whole.h"
void copy_half(void);
void copy_half(void) { first_half = second_half; }
