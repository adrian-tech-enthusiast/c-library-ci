#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/**
 * Lose a block on a path that ends with NULL, a macro of a system header.
 */
int *lose_behind_null(void);
int *lose_behind_null(void) {
  int *first = malloc(sizeof(int));
  if (first == NULL) {
    return NULL;
  }
  int *second = malloc(sizeof(int));
  if (second == NULL) {
    return NULL;
  }
  *first = 1;
  *second = *first;
  free(first);
  return second;
}

/**
 * Lose a block on a path that ends with EXIT_FAILURE, another macro.
 */
int lose_behind_failure(void);
int lose_behind_failure(void) {
  int *first = malloc(sizeof(int));
  if (first == NULL) {
    return EXIT_FAILURE;
  }
  int *second = malloc(sizeof(int));
  if (second == NULL) {
    return EXIT_FAILURE;
  }
  *first = 1;
  *second = *first;
  free(first);
  free(second);
  return EXIT_SUCCESS;
}

/**
 * Leave a file open.
 */
int lose_file(const char *path);
int lose_file(const char *path) {
  FILE *file = fopen(path, "r");
  if (file == NULL) {
    return EXIT_FAILURE;
  }
  int letter = fgetc(file);
  if (letter == EOF) {
    return EXIT_FAILURE;
  }
  fclose(file);
  return EXIT_SUCCESS;
}

/**
 * Copy a word with memcpy(), which hides the block at -O1 and above.
 */
static char *copy_word(const char *word) {
  size_t size = strlen(word) + 1;
  char *copy = malloc(size);
  if (copy == NULL) {
    return NULL;
  }
  memcpy(copy, word, size);
  return copy;
}

/**
 * Lose the copy of a word.
 */
int lose_copy(const char *word);
int lose_copy(const char *word) {
  char *copy = copy_word(word);
  if (copy == NULL) {
    return 1;
  }
  if (copy[0] == 'x') {
    return 2;
  }
  free(copy);
  return 0;
}
