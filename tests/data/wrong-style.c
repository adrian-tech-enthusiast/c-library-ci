// Doubles a value.
static int example_double(int value) {
  return 2 * value;
}

static int example_half(int value) {
   return value / 2;
}

/**
 * {@inheritdoc}
 */
static int example_layout(char* text, double number) {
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
static int example_first(void)
{
  //Nothing to add.
  return 1;
}

/**
 * Counts the threads.
 *
 * @return int
 *   The number of threads.
 */
static int example_threads(void) {
  int count = 0;
  #pragma omp parallel
  {
    count++;
  }
  return count;
}

