#include <stdlib.h>
#include "allocator.h"

/** A list. */
struct sized_list {
  double *values;
  struct sized_list *next;
};

/** Wrong in each line. */
void sizes_wrong(struct sized_list *list, size_t count) {
  double *first = malloc(count * sizeof(double));
  int *second = allocator_allocate(count, sizeof(int));
  struct sized_list *third = allocator_allocate_zeroed(1, sizeof(struct sized_list));
  list->values = calloc(count, sizeof(double));
  list->next = (struct sized_list *)allocator_resize(list->next, 1, sizeof (struct sized_list));
  second = aligned_alloc(16, 16 * sizeof(float));
}

/** Right: the variable says it, or nobody knows a variable. */
void* sizes_right(struct sized_list *list, size_t count) {
  double *first = malloc(count * sizeof(*first));
  list->values = allocator_allocate(count, sizeof(*list->values));
  char *text = malloc(count + 1);
  size_t size = count * sizeof(double);
  keep(first, text, size);
  return allocator_allocate(count, sizeof(double));
}
