/* The names of the parameters, number and count, are no names of this header, and size_t is one of the system. */
#ifndef CALLBACKS_H
#define CALLBACKS_H
#include <stddef.h>
int call_with_one(int (*function)(int number), int count);
size_t callback_size(void);
#endif
