/**
 * @file standard_names.c
 * @brief Names of the standard whose header the file includes itself, and others.
 */

#include <inttypes.h>
#include <string.h>
#include "standard_names.h"

/** {@inheritdoc} */
uint64_t count_letters(const char *text, struct count *count) {
  // Its own names, and fields: none of them is the standard's.
  size_t remove = 0;
  size_t floor = count->floor + count->rename(remove);

  // <inttypes.h> has the types of <stdint.h>, and <string.h> has size_t.
  uint64_t letter_count = strlen(text) + floor;
  if (letter_count > SIZE_MAX / 2) {
    return UINT64_C(0);
  }

  // A header is named once, at the first name.
  if (letter_count > INT_MAX) {
    errno = ERANGE;
    return INT_MAX;
  }
  (void)atomic_fetch_add(&count->total, 1);
  return letter_count;
}
