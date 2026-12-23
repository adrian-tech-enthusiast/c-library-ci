#include <assert.h>
#include <ctype.h>
#include <errno.h>
#include <math.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int value
 *   A value.
 *
 * @return int*
 *   The answer.
 */
int *example_address_of_a_local(int value);

/** {@inheritdoc} */
int *example_address_of_a_local(int value) {
  // Give.
  int local = value;
  int *address = &local;
  return address;
}
