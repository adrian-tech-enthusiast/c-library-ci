#ifndef RULES_FOR_COMMENTS_H
#define RULES_FOR_COMMENTS_H

#define RULES_BARE_IN_A_HEADER 1

struct rules_bare_type;

/**
 * A type whose fields stay hidden.
 */
struct rules_hidden_type;

extern const int rules_bare_count;

int rules_bare_function(int value);

/**
 * How bright it is.
 */
enum rules_shade {

  /**
   * Nothing is seen.
   */
  RULES_DARK,
  RULES_GRAY, // Half of it is seen.
  RULES_LIGHT,
  RULES_BRIGHT = 9,
};

/**
 * How large it is.
 */
enum rules_size {RULES_SMALL, RULES_LARGE};

/**
 * Do it.
 *
 * @param int value
 *   The value.
 *
 * @return int
 *   The answer.
 */
int rules_run(int value);

/**
 * Do it here. Its body is below the enums, and holds no value of one.
 *
 * @return int
 *   The answer.
 */
static inline int rules_run_here(void) {
  return 3;
}

static inline int rules_bare_inline(void) {
  return 3;
}

#endif // RULES_FOR_COMMENTS_H
