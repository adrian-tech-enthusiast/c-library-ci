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

