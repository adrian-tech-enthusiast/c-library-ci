
static int has_one(int first,
                   int second) {
  if (first == 1 | second == 1) {
    return 1;
  }
#ifdef EXAMPLE_LARGE
	return first > 9 || second > 9;
#else
  return first > 5 || second > 5;
#endif
}
