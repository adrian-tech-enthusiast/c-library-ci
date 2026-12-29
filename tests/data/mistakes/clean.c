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

/** {@inheritdoc} */
int example_clean(int value) {
  // Double it, whatever it may be: this line has a hundred characters, and another one is too much.
  // https://example.invalid/an-address-that-is-longer-than-a-hundred-characters/and-that-nobody-can-split-into-two-lines
  int twice = 2 * value; // The line of a note behind code can have more than a hundred characters, as code can.
  return twice;
}
