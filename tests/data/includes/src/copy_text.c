/* strdup() is a name of <string.h>, though not every program sees it. The other header has the line too. */
#define _POSIX_C_SOURCE 200809L
#include <string.h>
#include "../include/all_functions.h"
char *copy_text(const char *text) { return strdup(text); }
