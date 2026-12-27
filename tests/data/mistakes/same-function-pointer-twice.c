#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "example.h"

/**
 * Call a function.
 *
 * @param long number
 *   A number.
 * @param long (*change)(long value)
 *   The function.
 *
 * @return long
 *   The answer.
 */
static long call_function(long number, long (*change)(long value)) {
  return change(number);
}

/**
 * Do what this case plants.
 *
 * @param long (*change)(long value)
 *   The function.
 *
 * @return long
 *   The answer.
 */
long example_same_function_pointer(long (*change)(long value));

/** {@inheritdoc} */
long example_same_function_pointer(long (*change)(long value)) {
  return call_function(2, change);
}
