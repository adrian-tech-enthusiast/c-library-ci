struct example_first {
  int size;
};
#ifndef WRONG_GUARD_H
#define WRONG_GUARD_H
#ifndef EXAMPLE_SECOND_H
#define EXAMPLE_SECOND_H
#endif // EXAMPLE_SECOND_H
#endif
