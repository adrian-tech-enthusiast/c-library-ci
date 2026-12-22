#define REPEAT(text) example_repeat(text, 2)
#define EXAMPLE_FUNCTION(name) int name(int value)
#define EXAMPLE_FUNCTIONS(first, second) \
  int first(int value); \
  int second(int value)
EXAMPLE_FUNCTION(example_third);
struct example_work {
  int (*run)(int value);
};
int example_apply(int pick(int value), int value);
static inline int *twice(int *value) {
  return abs(*value) > 1 ? value : NULL;
}
