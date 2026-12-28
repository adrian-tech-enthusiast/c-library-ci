/**
 * Whether pthread_create() and pthread_join() fail; 0 is no.
 */
static int threads_fail = 0;

/**
 * The system's pthread_create().
 */
int __real_pthread_create(pthread_t *thread, const pthread_attr_t *attributes, void *(*function)(void *), void *context);

/**
 * The system's pthread_join().
 */
int __real_pthread_join(pthread_t thread, void **value);

int __wrap_pthread_create(pthread_t *thread, const pthread_attr_t *attributes, void *(*function)(void *), void *context);
int __wrap_pthread_join(pthread_t thread, void **value);

/**
 * Start a thread, or none while the threads fail.
 */
int __wrap_pthread_create(pthread_t *thread, const pthread_attr_t *attributes, void *(*function)(void *), void *context) {
  return (threads_fail != 0) ? EAGAIN : __real_pthread_create(thread, attributes, function, context);
}

/**
 * Wait for a thread, and say that this failed while the threads fail.
 */
int __wrap_pthread_join(pthread_t thread, void **value) {
  int status = __real_pthread_join(thread, value);
  return (threads_fail != 0) ? EINVAL : status;
}

/**
 * Let the system refuse a thread, and then the wait for one.
 *
 * @return int
 *   The number of checks that failed.
 */
static int test_refused_threads(void) {
  struct shared_count shared = {.count = 0};
  int lock_status = mtx_init(&shared.lock, mtx_plain);
  int failures = check("a lock for the refused threads", lock_status == thrd_success);
  thrd_t thread;
  threads_fail = 1;
  int refused_status = thrd_create(&thread, count_up, &shared);
  threads_fail = 0;
  failures += check("no thread starts", refused_status == thrd_error && shared.count == 0);
  int start_status = thrd_create(&thread, count_up, &shared);
  threads_fail = 1;
  int result = 0;
  int end_status = thrd_join(thread, &result);
  threads_fail = 0;
  failures += check("a thread that ended wrongly gives no result", start_status == thrd_success && end_status == thrd_error && result == 0);
  mtx_destroy(&shared.lock);
  return failures;
}
