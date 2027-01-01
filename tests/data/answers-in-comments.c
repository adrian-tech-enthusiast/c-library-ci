/**
 * @file answers_in_comments.c
 * @brief What the doc comments say about a yes or no, and about a pointer to a function.
 */

#include <stdatomic.h>
#include <stdbool.h>

/**
 * Wrong in each field: a number for an answer, and the type of an older version.
 */
struct wrong_answers {

  /**
   * 1 as soon as the thread has the lock.
   *
   * @var atomic_bool is_done.
   */
  atomic_bool is_done;

  /**
   * What it should answer: 1 for yes, 0 for no.
   *
   * @var const bool expected.
   */
  const bool expected;

  /**
   * Whether each part has run: 1 or 0.
   *
   * @var bool has_run[2].
   */
  bool has_run[2];

  /**
   * Train the learner.
   *
   * @var int (*train)(void *learner, int count).
   */
  enum answer_status (*train)(void *learner, int count);

  /**
   * Train it once more. Only the last name is another one.
   *
   * @var int (*train_again)(void *learner, int count,
   *   int limit).
   */
  int (*train_again)(void *learner, int count, int most);
};

/**
 * Right in each field: a number that is a number, and two fields on one line.
 */
struct right_answers {

  /**
   * True when its probabilities add up to 1. Each one is in its range, 0 to 1; otherwise 0.5.
   *
   * @var bool is_whole.
   */
  bool is_whole;

  /**
   * True when the numbers come in the order 0, 1, 2 and so on, also when there are 0 or 1 of them.
   *
   * @var atomic_bool keeps_order.
   */
  atomic_bool keeps_order;

  /**
   * 1 when it is open; otherwise 0. An int may say so.
   *
   * @var int open_count.
   */
  int open_count;

  /**
   * Train the learner.
   *
   * @var int (*train)(void *learner, int count,
   *   int limit).
   */
  int (*train)(void *learner, int count, int limit);

  /**
   * The first number and the last one.
   *
   * @var int first, last.
   */
  int first, second;
};

/**
 * Wait for the disk.
 *
 * @param bool is_slow
 *   1 to wait; 0 to go on at once.
 * @param int count
 *   1 when it is the first one.
 *
 * @return bool
 *   True when the disk is there, and nothing got lost. 0
 *   otherwise, also without a disk.
 */
static bool wait_for_disk(bool is_slow, int count);

/**
 * Compare two numbers.
 *
 * @param int first
 *   The first one.
 * @param bool *has_ended_out
 *   Receives true; otherwise, 1.
 *
 * @return bool
 *   0.
 */
static bool compare_numbers(int first, bool *has_ended_out);

/**
 * Look at a text.
 *
 * @param const bool is_strict
 *   -1 when nobody knows.
 *
 * @return bool
 *   True when every number is right. Otherwise 0. It has no other answer.
 */
static bool look_at_text(const bool is_strict);

/**
 * Right: the numbers are those of another function, or a value.
 *
 * @param bool is_above
 *   true when the step is above 0 and finite, or when it has 1 row; otherwise false.
 * @param size_t count
 *   0 for none; otherwise 1.
 *
 * @return bool
 *   true when the answer is 0, and for NULL with 0 values. 0 is none: nobody has set it. false when
 *   the function gives 1 each time, and 0 when the disk is full.
 */
static bool is_right(bool is_above, size_t count);
