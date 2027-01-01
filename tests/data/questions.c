#include <assert.h>
#include <ctype.h>
#include <math.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include "../include/questions.h"

/** Two values of one kind. */
struct question_kinds {
  enum question_kind kind;
  int count;
  bool is_open;
};

static atomic_flag question_flag = ATOMIC_FLAG_INIT;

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

/** Wrong: its name asks a question. */
static int is_large(int value) {
  static int has_run = 0;
  has_run++;
  return value > has_run;
}

/** Wrong: a function of the library with a name such as isdigit(). */
static int isgood(int value) {
  return value;
}

/** Right: what becomes a bool or a kind. */
static bool right_values(int count, enum question_kind kind, double value, const char *text) {
  bool one = (count > 2);
  bool two = isdigit(count);
  bool three = isnan(value) || question_is_old(2) || question_is_missing(value);
  three = question_is_old(3);
  bool four = (count > 2) ? true : false;
  bool five = (count > 2) ? one : !two;
  bool six = one & (count < 9);
  one |= two;
  one &= count > 3;
  one = kind == QUESTION_KIND_ROWS && text != NULL;
  two = one == two || one != isdigit(count) || one == (count > 2) || (one | two) == three;
  struct question_kinds none = {0};
  struct question_kinds named = {.kind = QUESTION_KIND_ROWS, .count = 0};
  enum question_kind list[2] = {0};
  enum question_kind wrong_on_purpose = (enum question_kind)7;
  kind = one ? QUESTION_KIND_ROWS : QUESTION_KIND_COLUMNS;
  kind = one ? kind : wrong_on_purpose;
  int number = (int)kind + list[kind];
  printf("%d %d\n", (int)kind, number);
  none.is_open = atomic_flag_test_and_set(&question_flag);
  return none.count > 0 || named.is_open || list[0] == wrong_on_purpose || three || four || five || six;
}

/** Wrong in each line that isn't empty. */
static bool wrong_values(int count, enum question_kind kind, const char *text) {
  bool one = question_find_kind(NULL, 0);
  bool two = count;
  bool three = text;
  bool four = (count > 2) ? count : 0;
  four = (count > 2) ? 1 : count;
  bool five = 1;
  bool six = (bool)kind;
  one = strcmp(text, "a");
  one |= question_find_kind(NULL, 0);
  one = question_has_kind(2);
  one |= two ? question_find_kind(NULL, 0) : true;
  one = false || kind;
  struct question_kinds made = {.is_open = kind, .kind = two};
  made.kind = question_is_open(NULL);
  made.kind = count > 2;
  made.kind = 1;
  made.kind = (enum question_kind)three;
  made = (struct question_kinds){.kind = 0, .count = 0};
  if (kind == 1) {
    return 0;
  }
  if (0 != kind) {
    return kind;
  }
  switch (kind) {
    case QUESTION_KIND_ROWS:
      return four;
    case 1:
      return five;
    default:
      return six;
  }
}

/** Wrong in each line but the first. */
static enum question_kind wrong_numbers(int count, bool more) {
  enum question_kind kind = QUESTION_KIND_ROWS;
  kind = count;
  kind = strcmp("a", "b");
  kind = more ? count : QUESTION_KIND_ROWS;
  kind = more ? QUESTION_KIND_ROWS : count;
  kind = more ? more : 0;
  kind = more ? 1 : QUESTION_KIND_ROWS;
  kind = more ? QUESTION_KIND_ROWS : count > 2;
  kind |= question_find_kind(NULL, 0);
  if (kind == more || question_is_open(NULL) == question_find_kind(NULL, 0)) {
    return count;
  }
  if (count != more) {
    return kind;
  }
  return is_large(count);
}

/** Wrong in each line but the last one. */
static int wrong_answers(enum question_kind kind, bool more) {
  int answer = question_find_kind(NULL, 0);
  int answers[2] = {kind, 0};
  answer = kind;
  answer += question_find_kind(NULL, 0);
  answer = more ? kind : 0;
  if (is_large(kind)) {
    return kind;
  }
  printf("%d\n", kind);
  answer = is_large(more ? 0 : kind);
  return answer + answers[0];
}

/** Right: an enum without a name, one of the system, a list, a loop, printf(), a parameter, and casts. */
static int right_names(void) {
  int number = QUESTION_ROOM;
  int order = memory_order_seq_cst;
  int kinds[2] = {QUESTION_KIND_ROWS, QUESTION_KIND_COLUMNS};
  for (int kind = QUESTION_KIND_ROWS; kind < 2; kind++) {
    number += kinds[kind];
  }
  number |= QUESTION_KIND_COLUMNS;
  printf("%d\n", QUESTION_KIND_ROWS);
  number = (int)QUESTION_KIND_COLUMNS + wrong_answers(QUESTION_KIND_ROWS, false);
  number += is_large((int)QUESTION_KIND_ROWS);
  return number + order;
}

/** The states and the events of a door, for a library that counts them. */
enum door_state { STATE_CLOSED, STATE_OPEN };
enum door_event { EVENT_PUSH, EVENT_LOCK };

/** How a question ends. */
enum question_status { QUESTION_OK, QUESTION_BAD };

/** Stand for a library that can't know the enums of its callers. */
static const size_t* find_step(const size_t *steps, size_t state, size_t event) {
  return (steps[state] == event) ? steps : NULL;
}

/** Right: as a size_t, a state is an index. */
static size_t give_state(void) { return STATE_OPEN; }

/** Right: a state in a variable, in a call and in a result. */
static size_t right_indexes(const size_t *steps, bool more) {
  size_t state = STATE_CLOSED;
  if (find_step(steps, STATE_OPEN, EVENT_PUSH) == NULL) {
    state = STATE_OPEN;
  }
  const size_t other = more ? STATE_OPEN : STATE_CLOSED;
  return (state == other) ? give_state() : EVENT_LOCK;
}

/** Wrong in each line but that of the door: a status is no count, and an int is no index. */
static size_t wrong_counts(const size_t *steps, bool more) {
  size_t count = QUESTION_BAD;
  const size_t other = more ? 3 : QUESTION_BAD;
  count = QUESTION_OK;
  int state = STATE_OPEN;
  unsigned int event = EVENT_PUSH;
  if (find_step(steps, QUESTION_OK, 1) == NULL || count == other || state > 1 || event > 1) { return QUESTION_BAD; }
  enum door_state door = STATE_OPEN;
  count = door;
  return door;
}

/** Wrong in each line that has a name of the enum. */
static int wrong_names(bool more) {
  int first = QUESTION_KIND_ROWS;
  long second = (QUESTION_KIND_COLUMNS);
  int third = more ? 2 : QUESTION_KIND_ROWS;
  first = QUESTION_KIND_COLUMNS;
  first = more ? QUESTION_KIND_ROWS : 2;
  if (is_large(QUESTION_KIND_COLUMNS)) {
    return QUESTION_KIND_COLUMNS;
  }
  if (is_large(more ? QUESTION_KIND_COLUMNS : 5) || second > 1 || first > third) {
    return more ? QUESTION_KIND_ROWS : QUESTION_KIND_COLUMNS;
  }
  return right_names() + (int)right_indexes(NULL, more) + (int)wrong_counts(NULL, more);
}

/** Wrong in each line. */
static enum question_kind wrong_kinds(bool more) {
  if (more) {
    return more;
  }
  if (is_large(2) || isgood(3) || right_values(1, 1, 2.0, "a") || wrong_values(1, more, "a") || wrong_answers(wrong_numbers(1, more), more) > wrong_names(more)) {
    return 1;
  }
  return QUESTION_KIND_ROWS;
}

/** {@inheritdoc} */
int question_fill(double *values, int length, int *count_out, int account) {
  *count_out = wrong_forms(NULL, account, wrong_kinds(true), 1U);
  return length + (int)values[0];
}

/** Wrong in each line, and right in the last two: a name can only look like a question. */
static enum question_kind kinds_by_name(enum question_kind is_taken) {
  const enum question_kind has_rows = is_taken;
  enum question_kind axis_kind = has_rows;
  return axis_kind;
}

/** Wrong, and right: a field. */
struct kinds_of_a_row {
  enum question_kind has_kind;
  enum question_kind kind;
};
