#include <assert.h>
#include <ctype.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include "../include/questions.h"

#define MOST 3
#define FLAG 4U

/** Right: what one file uses may count in an int. */
static int right_forms(const struct question_table *table, int row_count, enum question_kind kind) {
  bool more = true;
  double value = table->values[0];
  while (more && !table->is_open) {
    more = false;
  }
  if (isdigit(row_count) || isnan(value) || signbit(value) || isfinite(value) || isgreater(value, 2.0)) {
    return 1;
  }
  if (!question_is_open(table) || kind == QUESTION_KIND_ROWS || table->next != NULL) {
    return (table->row_count > 0) ? 1 : 2;
  }
  if (MOST) {
    return 1;
  }
  if (more == table->is_open || !(table->row_count == 1 && row_count < 2)) {
    return 1;
  }
  assert(table != NULL);
  for (; more;) {
    more = (row_count == 2);
  }
  return more ? 2 : 3;
}

/** Wrong in each line, but for the last one. */
static int wrong_forms(const struct question_table *table, int row_count, enum question_kind kind, unsigned int flags) {
  bool more = true;
  if (table->next) { return 1; }
  if (!table) { return 1; }
  if (row_count) { return 1; }
  while (flags) { flags--; }
  if (table->values[1]) { return 1; }
  if (flags & FLAG) { return 1; }
  if (question_run(NULL, NULL, 2)) { return 1; }
  if (strcmp("a", "b")) { return 1; }
  if (more && table->row_count) { return 1; }
  if (*table->row_limit || row_count > 2) { return 1; }
  if (table->values) { return 1; }
  if (kind) { return 1; }
  if (more && (kind)) { return 1; }
  if (!kind || more) { return 1; }
  assert(table);
  if (more == true) { return 1; }
  if (0 != more) { return 1; }
  if (question_is_open(table) == 1) { return 1; }
  if (feof(stdin)) { return 1; }
  do { flags++; } while (flags % 3);
  for (int i = 0; row_count - i; i++) { flags++; }
  return kind ? right_forms(table, 1, kind) : 2;
}

/** {@inheritdoc} */
int question_fill(double *values, int length, int *count_out, int account) {
  *count_out = wrong_forms(NULL, account, QUESTION_KIND_ROWS, 1U);
  return length + (int)values[0];
}
