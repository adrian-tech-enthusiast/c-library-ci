/**
 * @file habits_of_a_line.c
 * @brief Notes behind code, comparisons that are kept, lists over lines, and suffixes.
 */
#include <stddef.h>

/**
 * The sizes. The last line has no comma.
 */
static const size_t sizes[] = {
  1, 2,
  {3}, 4 // The largest one.
};

/**
 * The names: right. A list on one line has no comma at its end.
 */
static const char *const names[] = {
  "first", // One space: right.
  "https://second",
};

/**
 * The kinds. The last value has no comma.
 */
enum kind {
  KIND_FIRST,
  KIND_SECOND = sizeof(int[2])
};

/** {@inheritdoc} */
int count_kinds(size_t count, float limit) {
  int is_first = count == sizes[0];
  int is_second = (count == sizes[1]);
  int is_known = is_first != 0 || is_second != 0;  // With an || it needs none: right.
  int numbers[2] = {1, count == 2};// No space.
  is_known += count > 2;
  is_known += (count > 2) * (numbers[0] < 2);
  is_known = limit > 0.5f ? 1 : 0;
  is_known = (limit > 1e3f) ? 1 : 0;
  is_known = (limit > 2.F && limit < 0x1Fp3) ? 1 : 0;
  for (size_t i = 0; i < count; i++) { // A comparison of a loop is right.
    numbers[0] = names[i] == NULL && is_known != 0 ? 1 : 0;
  }
  if (count == 7) {
    return (is_known);
  }
  if (count == 8) {
    return (is_known == 0) + (is_first == 0);
  }
  if (count == 9) {
    return (int)count;
  }
  return is_second == 0;
}

