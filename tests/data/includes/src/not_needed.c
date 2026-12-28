/* printf() and time() stand in a comment and in a text only, and NULL comes with <string.h> too. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "callbacks.h"
const char *find_print(const char *text, int number, size_t count);
const char *find_print(const char *text, int number, size_t count) {
  return (text == NULL || number == 0 || count == 0) ? NULL : strstr(text, "printf(time())");
}
