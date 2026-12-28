/* It passes on what two_ways.c and copy_text.c include themselves too. */
#ifndef ALL_FUNCTIONS_H
#define ALL_FUNCTIONS_H
#include <stdlib.h>
#include <string.h>
#include "chosen.h"
#include "plain.h"
#include "pointer.h"
#define FUNCTION_COUNT 3
div_t half_of_the_count(void);
char *copy_text(const char *text);
static inline size_t text_length(const char *text) { return strlen(text); }
#endif
