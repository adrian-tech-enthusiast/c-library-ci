#include <assert.h>
#include <locale.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "../include/planted.h"

/**
 * What the check has to see through.
 */
#define GET_BLOCK malloc
#define OPEN_FILE fopen
#define READ_LINE fgets
#define SAY puts
#define READ_NUMBER strtod
#define DRAW rand
#define NOW time
#define SET_LANGUAGE setlocale
#define READ_COUNT sscanf
#define STOP exit
#define EXPECT assert
#define SEND raise

/**
 * Functions that a table hides.
 */
static const planted_free_function release = free;

int hide_calls(FILE *file, char *text);

/**
 * Call one function of each job behind a macro, and one behind a pointer.
 *
 * @param FILE *file
 *   A stream.
 * @param char *text
 *   A text.
 *
 * @return int
 *   A number.
 */
int hide_calls(FILE *file, char *text) {
  static const planted_text_function removers[] = {remove};
  void *block = GET_BLOCK(4);
  void* (*resize)(void *, size_t) = realloc;
  block = resize(block, 8);
  release(block);
  FILE *other = OPEN_FILE(text, "r");
  int (*finish)(FILE *) = &fclose;
  int count = finish(other);
  READ_LINE(text, 4, file);
  int (*write_letter)(int, FILE *) = fputc;
  count += write_letter(65, file);
  SAY(text);
  void (*write_text)(const char *) = perror;
  write_text(text);
  double number = READ_NUMBER(text, NULL);
  long (*read_long)(const char *, char **, int) = strtol;
  number += (double)read_long(text, NULL, 10);
  count += DRAW();
  void (*start)(unsigned int) = srand;
  start(5);
  time_t now = NOW(NULL);
  clock_t (*measure)(void) = clock;
  number += (double)measure() + (double)now;
  SET_LANGUAGE(LC_ALL, "C");
  char* (*look_up)(const char *) = getenv;
  const char *value = look_up(text);
  READ_COUNT(value, "%d", &count);
  planted_text_function read_count = atoi;
  count += read_count(text);
  if (count == 7) {
    STOP(1);
  }
  void (*leave)(void) = abort;
  if (count == 8) {
    leave();
  }
  EXPECT(count != 9);
  count += SEND(3);
  void (*(*listen)(int, void (*)(int)))(int) = signal;
  listen(3, NULL);
  _Static_assert(sizeof(int) == 4, "it passes");
  return count + (int)number;
}
