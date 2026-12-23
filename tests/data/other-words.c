/**
 * camelCase
 * StillOne
 */
#include <inttypes.h>
#ifdef EXAMPLE_NEVER_SET
#error Set neverSet first.
#endif
/**
 * A macro that gives its first value.
 */
#define EXAMPLE_FIRST(first, second) (first)
_Static_assert(sizeof(int) > 1, "anInt is too small");
/**
 * Two sizes.
 */
enum example_size {
  EXAMPLE_SIZE_ONE = EXAMPLE_FIRST(1, sizeof(int)),
  EXAMPLE_SIZE_TWO
};
/**
 * A text with names in it.
 */
static const char example_text[] = "aText \" MoreText %" PRIu64;
extern int example_mark(char mark, unsigned flags);
/**
 * Tells whether a mark is set.
 *
 * @param char mark
 *   The mark.
 * @param unsigned flags
 *   The flags.
 *
 * @return int
 *   1 when it is, otherwise 0.
 */
int example_mark(char mark, unsigned flags) {
  // It isn't AndThis's name.
  return mark == '\'' && flags == 0xFFu && example_text[0] == 'A' && flags > EXAMPLE_SIZE_TWO;
}
/** {@inheritdoc} */
