/**
 * Read a float as an unsigned int, which gives the compiler a free hand.
 */
unsigned int float_bits(float number);
unsigned int float_bits(float number) {
  const unsigned int *bits = (unsigned int *)&number;
  return *bits;
}
