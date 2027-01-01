#include <stddef.h>
#include "example.h"

/**
 * Take the first of some texts, a const char **names, as xoshiro256** does it: 2**3 of them.
 *
 * @param const char **names
 *   The texts. *names is the first one.
 * @param char **copies_out
 *   Receives the texts.
 *
 * @return int
 *   The answer.
 */
int example_stars_in_a_comment(const char **names, char **copies_out);

/** {@inheritdoc} */
int example_stars_in_a_comment(const char **names, char **copies_out) {
  // The char **copies_out may be NULL.
  return (names != NULL && copies_out != NULL) ? 1 : 0;
}
