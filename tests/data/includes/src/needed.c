/* Each line is needed: for a type, a macro, a member, a function, a name that stands only in a macro
   of this file, and one that no machine compiles. size_t belongs to <stddef.h>, though <string.h> has it. */
#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stddef.h>
#include <string.h>
#include "../include/area.h"
#include "callbacks.h"
#define LARGEST_WIDTH INT_MAX
int first_width(const struct shape *shapes);
void (*handler_of_all)(int) = SIG_IGN;
size_t area_of_square(size_t side) { return side * side + strlen(""); }
int first_width(const struct shape *shapes) { return shapes->width; }
int call_with_one(int (*function)(int number), int count) { return function(1) + count; }
#ifdef NO_MACHINE_SETS_THIS
int last_error(void) { return errno; }
#endif
