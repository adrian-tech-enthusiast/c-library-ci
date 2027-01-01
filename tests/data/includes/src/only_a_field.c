// A field of a struct and a variable of an inline function are no names of the header.
#include "../include/record.h"

int count_twice(int count) {
  int result = count + count;
  return result;
}
