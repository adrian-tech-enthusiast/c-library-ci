# A README whose example ends with a failure and says nothing

```c
#include <stdio.h>
#include <stdlib.h>

int main(void) {
  FILE *file = tmpfile();
  if (file == NULL) {
    return EXIT_FAILURE;
  }
  fclose(file);
  puts("There is room for a file.");
  return EXIT_SUCCESS;
}
```
