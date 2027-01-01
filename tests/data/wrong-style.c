// Doubles a value.
static int double_value(int value) {
  return 2 * value;
}

static int halve(int value) {
   return value / 2;
}

/**
 * {@inheritdoc}
 */
static int show_layout(char* text, double number) {
  if(text == NULL) return 1;
  int whole = (int) number;
  if (whole > 1) return whole;
  char *copy = (char *)malloc(4);
  if (copy == NULL){
    return whole;
  }
  else {
    free(copy);
  }
	enum { EXAMPLE_LIMIT = 4 };
  return EXAMPLE_LIMIT; 
}

/**
 *The first number, as docs/plan/14-
 * example.md says.
 *
 * @return int
 *   Always 1.
 */
static int first(void)
{
  //Nothing to add.
  return 1;
}

/**
 * Count the threads.
 *
 * @return int
 *   The number of threads.
 */
static int threads(void) {
  int count = 0;
  #pragma omp parallel
  {
    count++;
  }
  return count;
}

/** A pair of numbers.
 * It has two. */
struct example_pair {
  int first;

  /**
   * The second number.
   */
  int second;
};
/* The pairs. */
static const int example_pairs[] = { 1, 2 };

/**
 * Return the first pair.
 *
 * @return int
 *   The first pair.
 */
static int first_pair(void) {
  /**
   * Read it.
   */
  return example_pairs[0]; /* The first. */
}
