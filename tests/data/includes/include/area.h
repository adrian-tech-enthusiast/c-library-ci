/* A public header may pass another one of the library on, without a name of it. For a header of the
   system, it needs a use as every file does. */
#ifndef AREA_H
#define AREA_H
#include <limits.h>
#include <stddef.h>
#include "shape.h"
size_t area_of_square(size_t side);
#endif
