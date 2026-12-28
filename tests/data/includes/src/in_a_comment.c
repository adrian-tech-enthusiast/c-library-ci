/* Nobody looks at a line in a comment, also when no such header is there. <stdio.h> below isn't included, so
   <stdlib.h> is the one line of this file for NULL, though it compiles without it.
#include <locale.h>
#include "nowhere.h"
*/
#include <stdlib.h>
#include "callbacks.h"
/*
#include <stdio.h>
*/
int count_callbacks(const char *text);
int count_callbacks(const char *text) { return (text == NULL || callback_size() == 0) ? 0 : 1; }
