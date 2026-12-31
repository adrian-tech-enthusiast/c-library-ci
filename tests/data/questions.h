#ifndef QUESTIONS_H
#define QUESTIONS_H

#include <math.h>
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
 * How much there is room for.
 */
enum {
  QUESTION_ROOM = 16,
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

/** Wrong: a job whose int says nothing. A comparison for qsort() has a reason. */
typedef int (*question_step_function)(void *context);
typedef int (*question_compare_function)(const void *first, const void *second);
typedef void (*question_end_function)(int (*step)(void *context), void *context);
typedef int question_answer;

/**
 * What runs. The first four are wrong.
 */
struct question_loop {
  int (*step)(void *context);
  int use_decay;
  int is_open;
  const int has_rows;
  void (*end)(int status);
  bool (*is_last)(void *context);
  question_step_function next_step;
  int used;
};

/** Wrong: a hidden int, and three parameters. */
question_answer question_loop_run(struct question_loop *loop, int with_bias, int is_first,
  int (*step)(void *context), question_step_function last_step);

/** Right: isnan() makes clang declare a function of its own here, which returns an int. */
static inline bool question_is_missing(double value) {
  return isnan(value);
}

/** Wrong here, and yet its answer is a yes or no. The second one is a kind, whatever its name says. */
int question_is_old(int value);
enum question_kind question_has_kind(int value);

/** Wrong, and seen once: the source includes it too. */
static inline size_t question_half(size_t row) {
  return row ? row / 2 : 0;
}

#endif // QUESTIONS_H
