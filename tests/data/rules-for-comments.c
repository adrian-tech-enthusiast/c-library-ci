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
  2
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
  RULES_END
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
