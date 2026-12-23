#include <stdio.h>

/**
 * Give a number below 5.
 */
static size_t below_five(size_t number) {
  return number % 5;
}

/**
 * Write at most four keys. Each one fits, but at -O0 gcc doesn't look into
 * below_five(), and warns that a key may be cut off.
 */
void write_keys(size_t number);
void write_keys(size_t number) {
  size_t key_count = below_five(number);
  for (size_t i = 0; i < key_count; i++) {
    if (i > 0) {
      puts(",");
    }
    char key[8];
    snprintf(key, sizeof(key), "key %zu", i);
    puts(key);
  }
}
