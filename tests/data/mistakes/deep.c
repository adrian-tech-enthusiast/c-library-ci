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
 * @param int a
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_deep(int a);

/** {@inheritdoc} */
int example_deep(int a) {
  // Deep.
  if (a > 0) {
    if (a > 1) {
      if (a > 2) {
        if (a > 3) {
          return 4;
        }
      }
    }
  }
  return 0;
}
