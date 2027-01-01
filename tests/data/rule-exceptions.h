#ifndef EXAMPLE_RULE_EXCEPTIONS_H
#define EXAMPLE_RULE_EXCEPTIONS_H

#include <stddef.h>

/**
 * Measure the text that printf() would write.
 *
 * @param const char *format
 *   The format. The compiler compares each value behind it with this text.
 *
 * @return size_t
 *   The length of the text, or 0 when it can't be written.
 */
__attribute__((format(printf, 1, 2))) size_t example_measure_text(const char *format, ...);

#endif // EXAMPLE_RULE_EXCEPTIONS_H
