/* Both headers have NULL, and one of them is enough. The first line goes, and then the second one stays, though
   the file compiles without both. */
#include <stdio.h>
#include <stdlib.h>
#include "callbacks.h"
int is_nothing(const char *text);
int is_nothing(const char *text) { return text == NULL && callback_size() == 0; }
