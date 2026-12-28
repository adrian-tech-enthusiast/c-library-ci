/**
 * What two threads share.
 */
struct shared_count {

  /**
   * The lock of the count.
   *
   * @var mtx_t lock.
   */
  mtx_t lock;

  /**
   * How often the threads have counted.
   *
   * @var int count.
   */
  int count;
};

/**
 * Count to 1,000: what a thread runs.
 *
 * @param void *context
 *   The struct shared_count.
 *
 * @return int
 *   Always 7, so that a check can ask for it.
 */
static int count_up(void *context) {
  struct shared_count *shared = context;
  for (int i = 0; i < 1000; i++) {
    (void)mtx_lock(&shared->lock);
    shared->count++;
    (void)mtx_unlock(&shared->lock);
  }
  return 7;
}

/**
 * Let two threads count together.
 *
 * @return int
 *   The number of checks that failed.
 */
static int test_threads(void) {
  struct shared_count shared = {.count = 0};
  int lock_status = mtx_init(&shared.lock, mtx_plain);
  int failures = check("a lock is made", lock_status == thrd_success);
  thrd_t first_thread;
  thrd_t second_thread;
  fail_next_malloc();
  int first_status = thrd_create(&first_thread, count_up, &shared);
  const char *no_memory = example_repeat("abcde", 1);
  failures += check("a thread starts without a call of malloc()", first_status == thrd_success && no_memory == NULL);
  int second_status = thrd_create(&second_thread, count_up, &shared);
  failures += check("a second thread starts", second_status == thrd_success);
  int result = 0;
  int first_end = thrd_join(first_thread, &result);
  failures += check("a thread gives its result", first_end == thrd_success && result == 7);
  int second_end = thrd_join(second_thread, NULL);
  failures += check("a result can be left out", second_end == thrd_success);
  failures += check("two threads count together", shared.count == 2000);
  mtx_destroy(&shared.lock);
  return failures;
}
