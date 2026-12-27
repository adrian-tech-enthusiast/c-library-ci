#include <stddef.h>
#include <example.h>

void* malloc(size_t size) {
  (void)size;
  return NULL;
}

int main(void) {
  const char *text = example_repeat("a", 2);
  return (text == NULL) ? 0 : 1;
}
