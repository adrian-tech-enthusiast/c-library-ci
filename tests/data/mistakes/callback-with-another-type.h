#ifndef CALLBACK_WITH_ANOTHER_TYPE_H
#define CALLBACK_WITH_ANOTHER_TYPE_H

/**
 * What compares two numbers.
 */
struct example_comparer {

  /**
   * Compare the numbers.
   *
   * @var int (*compare)(double first, double second).
   */
  double (*compare)(double first, double second);
};

#endif // CALLBACK_WITH_ANOTHER_TYPE_H
