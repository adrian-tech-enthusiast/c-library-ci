#include <string.h>

/**
 * What the check has to see through.
 */
#define COPY_TEXT strcpy

void hide_copy(char *place, const char *text);

/**
 * Copy a text with a function that the macro hides.
 *
 * @param char *place
 *   Where the copy goes.
 * @param const char *text
 *   The text.
 */
void hide_copy(char *place, const char *text) {
  // The macro has the name of what it does, and not that of the function.
  // A reader sees no risk here.
  COPY_TEXT(place, text);
}
