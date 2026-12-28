#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <threads.h>
#include "../include/word.h"

static mtx_t lock;
static int call_count = 0;

static int count_call(void *context) {
  (void)context;
  mtx_lock(&lock);
  call_count++;
  mtx_unlock(&lock);
  return 0;
}

char* word_copy(const char *word) {
  thrd_t threads[2];
  mtx_init(&lock, mtx_plain);
  for (int i = 0; i < 2; i++) {
    if (thrd_create(&threads[i], count_call, NULL) != thrd_success) {
      return NULL;
    }
  }
  for (int i = 0; i < 2; i++) {
    thrd_join(threads[i], NULL);
  }
  mtx_destroy(&lock);
  char *copy = malloc(strlen(word) + 1);
  if (copy != NULL) {
    strcpy(copy, word);
  }
  return copy;
}
