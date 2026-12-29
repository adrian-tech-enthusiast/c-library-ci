/* Each branch has a line for the header, and so has the code behind them. */
#include <float.h>
#ifdef PLANTED
#include <limits.h>
#ifdef PLANTED_TOO
#endif
#else
#include <limits.h>
#endif
#include <limits.h>

int planted_count(void);

int planted_count(void) {
  return DBL_DIG + CHAR_BIT;
}
