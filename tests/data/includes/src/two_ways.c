/* It compiles without each of the first four lines, because the last header has them too. They stay for their
   names, and <stdlib.h> is the one line of this file for NULL. */
#include <stdlib.h>
#include "../include/chosen.h"
#include "../include/plain.h"
#include "../include/pointer.h"
#include "../include/all_functions.h"
int count_functions(pointer_function first, plain_function *second);
int count_functions(pointer_function first, plain_function *second) {
  return (first == NULL || second == NULL || chosen_function(1) == NULL) ? 0 : FUNCTION_COUNT;
}
