/* Both have NULL, so one of them is enough. The other one has to stay. */
#include <stdlib.h>
#include <string.h>
const char *nothing(void);
const char *nothing(void) { return NULL; }
