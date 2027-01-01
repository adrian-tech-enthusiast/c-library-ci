/**
 * @file places.h
 * @brief Functions whose arguments can change places, and some whose can't.
 */

#include <stddef.h>

void places_join(const char *folder, const char *name);
void places_repeat(char letter, const char *text);
void places_cut(int from, size_t to);
void places_copy_all(const double *values, double *copies_out, size_t count, size_t step);
void places_shared(const char *text);

static inline int places_smaller(int first, int second) {
  return (first < second) ? first : second;
}

static inline int places_internal_larger(int first, int second) {
  return (first < second) ? second : first;
}
