#include "shared-functions.h"

static int word_internal_total;
static int read_all(int count) {
  int word_internal_sum = word_internal_read(count);
  return word_internal_sum;
}
static int word_internal_hidden(int count) {
  return count;
}
int word_internal_read(int count) {
  return count;
}
int word_internal_double(int count);
static const char* word_internal_name(void);
