// It compiles without the second line. The constant is a name of that header, so the line stays.
#include "../include/records.h"
#include "../include/record.h"

int add_open(void) {
  return records_add(RECORD_OPEN);
}
