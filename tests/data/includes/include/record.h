#ifndef RECORD_H
#define RECORD_H

/**
 * What a record can be.
 */
enum record_kind {
  RECORD_OPEN,
  RECORD_CLOSED,
};

struct record {
  int count;
};

static inline int record_double(int number) {
  int result = 2 * number;
  return result;
}

#endif // RECORD_H
