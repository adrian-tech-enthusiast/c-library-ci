#include "example.h"

/** The kinds of a table. */
enum example_kind {
  /** It has rows. */
  EXAMPLE_KIND_ROWS = 0,
  /** It has columns. */
  EXAMPLE_KIND_COLUMNS = 1,
};

/**
 * Do what this case plants.
 *
 * @param enum example_kind kind
 *   The kind.
 *
 * @return int
 *   The answer.
 */
int example_bare_enum(enum example_kind kind);

/** {@inheritdoc} */
int example_bare_enum(enum example_kind kind) {
  if (kind) {
    return 2;
  }
  return 1;
}
