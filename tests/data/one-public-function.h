/**
 * Macros that look like functions.
 */
#define REPEAT(text) example_repeat(text, 2)
#define EXAMPLE_FUNCTION(name) int name(int value)
#define EXAMPLE_FUNCTIONS(first, second) \
  int first(int value); \
  int second(int value)
/**
 * A function that a macro declares.
 */
EXAMPLE_FUNCTION(example_third);
/**
 * Something to do.
 */
struct example_work {

  /**
   * What to run.
   *
   * @var int (*run)(int value).
   */
  int (*run)(int value);
};
/**
 * Call a function.
 *
 * @param int pick(int value)
 *   The function.
 * @param int value
 *   Its value.
 *
 * @return int
 *   What it gives.
 */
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
static inline int* twice(int *value) {
  return (abs(*value) > 1) ? value : NULL;
}
/** {@inheritdoc} */
