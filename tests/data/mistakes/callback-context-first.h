#ifndef CALLBACK_CONTEXT_FIRST_H
#define CALLBACK_CONTEXT_FIRST_H

#include <stdbool.h>

/**
 * Look at a number.
 */
typedef bool (*example_look_function)(const void *context, int number);

#endif // CALLBACK_CONTEXT_FIRST_H
