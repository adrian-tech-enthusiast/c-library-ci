#define REPEAT(text) example_repeat(text, 2)
#define EXAMPLE_FUNCTION(name) int name(int value)
#define EXAMPLE_FUNCTIONS(first, second) \
  int first(int value); \
  int second(int value)
EXAMPLE_FUNCTION(example_third);
struct example_work {
  /**
   * What to run.
   *
   * @var int (*run)(int value).
   */
  int (*run)(int value);
};
int example_apply(int pick(int value), int value);
/**
 * Return a value when it is large enough.
 *
 * @param int *value
 *   The value.
 *
 * @return int*
 *   The value, or NULL.
 */
static inline int *twice(int *value) {
  return abs(*value) > 1 ? value : NULL;
}
