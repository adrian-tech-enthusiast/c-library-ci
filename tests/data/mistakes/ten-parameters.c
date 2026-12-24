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
 * @param int b
 *   A value.
 * @param int d
 *   A value.
 * @param int e
 *   A value.
 * @param int f
 *   A value.
 * @param int g
 *   A value.
 * @param int h
 *   A value.
 * @param int k
 *   A value.
 * @param int m
 *   A value.
 * @param int n
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_ten_parameters(int a, int b, int d, int e, int f, int g, int h, int k, int m, int n);

/** {@inheritdoc} */
int example_ten_parameters(int a, int b, int d, int e, int f, int g, int h, int k, int m, int n) {
  // Add.
  return a + b + d + e + f + g + h + k + m + n;
}
