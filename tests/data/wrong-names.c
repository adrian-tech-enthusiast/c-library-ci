enum exampleKind {
  EXAMPLE_KIND_ONE = (1),
  kind_two,
};
#define one_more(x) ((x) + 1)
static const double HALF = 0.5;
struct EXAMPLE_PAIR {
  int firstValue;
};
static const struct example_pair PAIRS[2];
static const char *WORD = "a";
static const char mark = '\''; static const int secondValue = 2;
static int example_first(struct EXAMPLE_PAIR *pair) {
  return pair->firstValue;
}
