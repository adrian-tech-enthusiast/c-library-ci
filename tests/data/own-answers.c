#include <stdbool.h>
#include <stdio.h>
#include "../include/own_answers.h"
#include "other.h"

#define DO_TWICE(call) do { call; call; } while (0)

/** A function of this file. */
static int count_words(const char *text) {
  return (text[0] == 'a') ? 1 : 0;
}

/** Wrong in each line: nobody looks at these answers. */
void own_wrong(const char *text) {
  (void)count_words(text);
  (void)own_open(text); // A comment is no answer.
  (void)own_length(text);
  (void)
    own_open(
      text);
  ((void)(own_open(text)));
  DO_TWICE((void)count_words(text));
}

/** Right: C, another library, the linker's own name, a parameter, a function that was handed over, and a sum. */
enum own_status own_right(const char *text, own_function function) {
  char copy[8];
  (void)text;
  (void)snprintf(copy, sizeof(copy), "%s", text);
  (void)other_save(copy);
  (void)__real_own_save(copy);
  (void)function(text);
  (void)(count_words(text) + 1);
  return own_open(text);
}

/** Wrong in each line but the first and the last one. */
enum own_status own_truths(bool is_open) {
  enum own_status status = OWN_OK;
  status = true;
  status = is_open ? OWN_OK : false;
  enum own_status statuses[2] = {true, OWN_OK};
  if (statuses[0] == OWN_CLOSED) {
    return false;
  }
  return status;
}
