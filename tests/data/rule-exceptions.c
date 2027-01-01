#include <stdarg.h>
#include <stdio.h>
#include "../include/example_rule_exceptions.h"

/** {@inheritdoc} */
size_t example_measure_text(const char *format, ...) {
  va_list values;
  va_start(values, format);
  int length = vsnprintf(NULL, 0, format, values);
  va_end(values);
  return (length > 0) ? (size_t)length : 0;
}
