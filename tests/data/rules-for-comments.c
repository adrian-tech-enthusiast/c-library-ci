#include "rules_for_comments.h"

#define RULES_BARE 1
#define RULES_UNDER_A_BARE_ONE 2

/**
 * Three values share this.
 */
#define RULES_LOWEST 1
#define RULES_HIGHEST 9
#define RULES_BETWEEN 5

#define RULES_BEHIND_AN_EMPTY_LINE 3

// This is no doc comment.
#define RULES_UNDER_A_NOTE 3

/**
 * An empty line parts this from the code.
 */

#define RULES_PARTED 4

/**
 * Two variables share this.
 */
static const int first_value = 1;
static const int second_value = 2;

static const int bare_value = 3;

/**
 * A table.
 */
static const int table[] = {
  1,
  2,
};
static const int value_under_a_table = 2;

static int rules_is_declared_early(int value);

_Static_assert(sizeof(int) == 4, "An int has 32 bits.");

struct rules_bare_pair {

  /**
   * One.
   *
   * @var int first.
   */
  int first;
};

typedef int rules_bare_number;

/**
 * In a source, the name of a value may say enough.
 */
enum rules_step {
  RULES_START,
  RULES_END,
};

/**
 * In a source, a short one may stand on one line.
 */
enum rules_turn {RULES_LEFT, RULES_RIGHT};

/**
 * A macro right above a function doesn't give it a comment.
 *
 * TODO: this one has no issue.
 */
#define RULES_LAST 5
static int rules_without_a_comment(void) {
  return RULES_LAST;
}

/**
 * Do it.
 *
 * @param int value
 *   The value. TODO: this one has it on the
 *   next line, #12.
 *
 * @return int
 *   The answer.
 */
static int rules_is_declared_early(int value) {
#define RULES_INSIDE_A_FUNCTION 6
  // TODO: say more.
  // TODO #12: say more.
  // TODO #: say which.
  // TODOS and MY_TODO are other words.
  const char *text = "TODO: a text is no comment, and neither is // value = 3;";
  // value = 3;
  //value = value + 1;
  // const int other = value;
  // struct pair *pair = NULL;
  // table[value] += 2;
  // pair->first = 2;
  // rules_without_a_comment();
  // return;
  // return value;
  // The list ends with a mark that is no code;
  // x = 2 and y = 3; both are set above;
  // rules_run(value) gives 3; the other one gives 4;
  // value is set
  value++; // value = 4;
  // A dash — and more.
  return text[0] == 'é';
}

/**
 * Count the values.
 */
static void rules_order_1(void) {
}

/**
 * Process the values, one by one.
 */
static void rules_order_2(void) {
}

/**
 * Re-read the file.
 */
static void rules_order_3(void) {
}

/**
 * Forward the message to the next one.
 */
static void rules_order_4(void) {
}

/**
 * Go.
 */
static void rules_order_5(void) {
}

/**
 * Do it: nothing else.
 */
static void rules_order_6(void) {
}

/**
 * Counts the values.
 */
static void rules_order_7(void) {
}

/**
 * Computes, and compares.
 */
static void rules_order_8(void) {
}

/**
 * Is it there?
 */
static void rules_order_9(void) {
}

/**
 * A test of the values.
 */
static void rules_order_10(void) {
}

/**
 * The number of values.
 */
static void rules_order_11(void) {
}

/**
 * Whether a value is there.
 */
static void rules_order_12(void) {
}

/**
 * If it is there, count it.
 */
static void rules_order_13(void) {
}

/**
 * Unit test for rules_run().
 */
static void rules_order_14(void) {
}

/**
 * Main function.
 */
static void rules_order_15(void) {
}

/**
 * Matrix addition.
 */
static void rules_order_16(void) {
}

/**
 * Forward pass: y = W * x.
 */
static void rules_order_17(void) {
}

/**
 * Backward pass over the rows.
 */
static void rules_order_18(void) {
}

/**
 * fstat(), failing once.
 */
static void rules_order_19(void) {
}

/**
 * count the values.
 */
static void rules_order_20(void) {
}

/**
 * NaN is refused.
 */
static void rules_order_21(void) {
}

/**
 * 2 values are added.
 */
static void rules_order_22(void) {
}

/**
 * @return int
 *   The answer.
 */
static int rules_no_sentence(void) {
  return 3;
}

/**
 *
 * Counts below an empty line.
 */
static void rules_below_an_empty_line(void) {
}

/**
 * Counts what a caller adds.
 */
typedef int (*rules_counter)(int value);

/**
 * The values.
 */
struct rules_values {

  /**
   * Their number.
   *
   * @var int count.
   */
  int count;
};

/** {@inheritdoc} */
/**
 * What a run counts.
 */
struct rules_counts {

  /**
   * This was the comment of a field that is gone.
   */
  /**
   * How many there are.
   *
   * @var int count.
   */
  int count;
};

/**
 * The two values below belong together. An empty line parts this from the first.
 */

/**
 * The smaller one.
 */
static const int smaller_value = 1;

/**
 * The larger one.
 */
static const int larger_value = 2;
