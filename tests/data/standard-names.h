#ifndef STANDARD_NAMES_H
#define STANDARD_NAMES_H

#include <errno.h>
#include <limits.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

/** What is counted. */
struct count {
  size_t floor;
  size_t (*rename)(size_t);
  _Atomic size_t total;
  int limit[INT_MAX > ERANGE];
};

uint64_t count_letters(const char *text, struct count *count);

#endif // STANDARD_NAMES_H
