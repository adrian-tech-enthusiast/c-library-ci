/*
  +----------------------------------------------------------------------+
  | Copyright 2026 Adrián Morelos                                        |
  +----------------------------------------------------------------------+
  | This source file is subject to the Apache License 2.0 that is        |
  | bundled with this package in the file LICENSE, and is available      |
  | through the World Wide Web at                                        |
  | <https://www.apache.org/licenses/LICENSE-2.0>.                       |
  |                                                                      |
  | SPDX-License-Identifier: Apache-2.0                                  |
  +----------------------------------------------------------------------+
  | Author: Adrián Morelos <https://github.com/adrian-tech-enthusiast>   |
  +----------------------------------------------------------------------+
*/

/**
 * @file thread_functions.c
 * @brief Start threads, and lock, with the POSIX functions that gcc's ThreadSanitizer knows.
 *
 * Only the job thread-sanitizer links this file, into each program of the tests. The
 * sanitizer sees a thread or a lock through functions such as pthread_create(). It doesn't
 * know those of <threads.h>, and a program that calls the C library's thrd_create() stops
 * with a wrong address. So this file has functions with the same names, and a program takes
 * its own before the C library's. The library itself stays plain C11.
 *
 * The lock of a stream, flockfile(), is a function of the C library that the sanitizer
 * doesn't know either. The three functions for it here call the C library's under their
 * other names, and tell the sanitizer.
 *
 * A function that is missing here stops the job with its name. See check_thread_functions()
 * in helper.sh.
 */

/**
 * Asks the system's headers for POSIX: the lock of a stream isn't part of C11.
 */
#define _POSIX_C_SOURCE 200809L

#include <pthread.h>
#include <sanitizer/tsan_interface.h>
#include <semaphore.h>
#include <stdint.h>
#include <stdio.h>
#include <threads.h>

/**
 * Take the lock of a stream: the C library's own flockfile(), under its other name in glibc.
 * No header declares it.
 *
 * @param FILE *stream
 *   The stream.
 */
void _IO_flockfile(FILE *stream);

/**
 * Take the lock of a stream when it is free: the C library's own ftrylockfile().
 *
 * @param FILE *stream
 *   The stream.
 *
 * @return int
 *   0 when this thread has the lock now.
 */
int _IO_ftrylockfile(FILE *stream);

/**
 * Give the lock of a stream back: the C library's own funlockfile().
 *
 * @param FILE *stream
 *   The stream.
 */
void _IO_funlockfile(FILE *stream);

_Static_assert(sizeof(mtx_t) >= sizeof(pthread_mutex_t), "a mtx_t has room for a pthread_mutex_t");
_Static_assert(_Alignof(mtx_t) >= _Alignof(pthread_mutex_t), "a mtx_t can hold a pthread_mutex_t");

/**
 * What a new thread needs to begin.
 *
 * It stands on the stack of the thread that starts the new one, and not in a block of
 * malloc(): the tests of a library can replace that function, and count its calls.
 */
struct thread_start {

  /**
   * The function that the thread runs.
   *
   * @var thrd_start_t function.
   */
  thrd_start_t function;

  /**
   * What the function gets.
   *
   * @var void *context.
   */
  void *context;

  /**
   * It is posted when the new thread has its own copy of the two above.
   *
   * @var sem_t is_copied.
   */
  sem_t is_copied;
};

/**
 * Run the function of a new thread, as pthread_create() wants it.
 *
 * @param void *context
 *   The struct thread_start, which is gone after sem_post().
 *
 * @return void*
 *   What the function gave, as a number.
 */
static void* run_thread(void *context) {
  struct thread_start *start = context;
  thrd_start_t function = start->function;
  void *function_context = start->context;
  (void)sem_post(&start->is_copied); // It fails only for a wrong semaphore or a full count, and this one counts from 0 to 1.
  return (void *)(intptr_t)function(function_context);
}

/**
 * Give the answer of <threads.h> for a status of POSIX.
 *
 * @param int status
 *   What a pthread function gave: 0 on success.
 *
 * @return int
 *   thrd_success or thrd_error.
 */
static int convert_status(int status) {
  return (status == 0) ? thrd_success : thrd_error;
}

/** {@inheritdoc} */
int thrd_create(thrd_t *thread, thrd_start_t function, void *context) {
  struct thread_start start = {.function = function, .context = context};
  int semaphore_status = sem_init(&start.is_copied, 0, 0);
  if (semaphore_status != 0) {
    return thrd_error;
  }

  // The new thread has done nothing yet when it posts, so waiting for it hides no mistake.
  int create_status = pthread_create(thread, NULL, run_thread, &start);
  if (create_status == 0) {
    int wait_status = sem_wait(&start.is_copied);
    while (wait_status != 0) { // A signal came first.
      wait_status = sem_wait(&start.is_copied);
    }
  }
  (void)sem_destroy(&start.is_copied); // It fails only for a wrong semaphore, and no thread waits for this one any more.
  return convert_status(create_status);
}

/** {@inheritdoc} */
int thrd_join(thrd_t thread, int *result) {
  void *value = NULL;
  int join_status = pthread_join(thread, &value);
  if (join_status == 0 && result != NULL) {
    *result = (int)(intptr_t)value;
  }
  return convert_status(join_status);
}

/** {@inheritdoc} */
int mtx_init(mtx_t *mutex, int type) {
  if (type != mtx_plain) {
    fputs("Error: thread_functions.c of c-library-ci knows only a mutex of the type mtx_plain.\n", stderr);
    return thrd_error;
  }
  int init_status = pthread_mutex_init((pthread_mutex_t *)mutex, NULL);
  return convert_status(init_status);
}

/** {@inheritdoc} */
int mtx_lock(mtx_t *mutex) {
  int lock_status = pthread_mutex_lock((pthread_mutex_t *)mutex);
  return convert_status(lock_status);
}

/** {@inheritdoc} */
int mtx_unlock(mtx_t *mutex) {
  int unlock_status = pthread_mutex_unlock((pthread_mutex_t *)mutex);
  return convert_status(unlock_status);
}

/** {@inheritdoc} */
void mtx_destroy(mtx_t *mutex) {
  (void)pthread_mutex_destroy((pthread_mutex_t *)mutex); // mtx_destroy() has no answer to give, and the sanitizer names a mutex that is still locked.
}

/** {@inheritdoc} */
void flockfile(FILE *stream) {
  _IO_flockfile(stream);
  __tsan_acquire(stream);
}

/** {@inheritdoc} */
int ftrylockfile(FILE *stream) {
  int lock_status = _IO_ftrylockfile(stream);
  if (lock_status == 0) {
    __tsan_acquire(stream);
  }
  return lock_status;
}

/** {@inheritdoc} */
void funlockfile(FILE *stream) {
  __tsan_release(stream);
  _IO_funlockfile(stream);
}
