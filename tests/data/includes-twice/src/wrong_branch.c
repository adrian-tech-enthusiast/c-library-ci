/* The header stands above the branches already. */
#include <limits.h>
#ifdef PLANTED
#include <limits.h>
#else
#include <limits.h>
#endif

int planted_count(void);

int planted_count(void) {
  return CHAR_BIT;
}
