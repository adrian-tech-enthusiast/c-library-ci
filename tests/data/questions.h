#ifndef QUESTIONS_H
#define QUESTIONS_H

#include <stdbool.h>
#include <stddef.h>

/**
 * The kinds of a table.
 */
enum question_kind {
  QUESTION_KIND_ROWS = 0,
  QUESTION_KIND_COLUMNS = 1,
};

/**
 * A table. Only column_count and its neighbor are wrong.
 */
struct question_table {
  size_t row_count;
  int column_count;
  int *row_limit, color;
  double values[4];
  struct question_table *next;
  bool is_open;
};

/**
 * A function that the table calls.
 */
typedef int (*question_job)(void *context);

/** Right: the answer says what it is. */
enum question_kind question_find_kind(const struct question_table *table, size_t length);

/** Right. */
bool question_is_open(const struct question_table *table);

/** Wrong: an int, and two that count. */
int question_fill(double *values, int length, int *count_out, int account);

/** An exception: it has a reason. */
int question_run(question_job job, void *context, int length);

/** Wrong, on a second line. */
const char* question_name(const struct question_table *table,
  int row);

/** Right: only this header sees it. */
static inline size_t question_double(size_t row) {
  return 2 * row;
}

/** Wrong, and seen once: the source includes it too. */
static inline size_t question_half(size_t row) {
  return row ? row / 2 : 0;
}

#endif // QUESTIONS_H
