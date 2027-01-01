#include <stdlib.h>

char* giveColour(size_t size);

/**
 * Give room for the name of a colour. The name of this function, its words, the line without a
 * space in front of its bracket and its call each break a rule of another script.
 *
 * @param size_t size
 *   How many bytes.
 *
 * @return char*
 *   The room, or NULL.
 */
char* giveColour(size_t size){
  return malloc(size);
}
