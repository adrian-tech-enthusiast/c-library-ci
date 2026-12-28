/**
 * @file stars.c
 * @brief Hold each place where a star can stand, right and wrong.
 */

#include <stdio.h>
#include <stdlib.h>
#include "stars.h"

/**
 * Hold what a function needs.
 */
struct star_box {

  /**
   * The text.
   *
   * @var char *text.
   */
  char *text;

  /**
   * Open a file.
   *
   * @var FILE* (*open_file)(const char *path).
   */
  FILE* (*open_file)(const char *path);

  /**
   * Open a file, with the star at the name.
   *
   * @var FILE *(*open_late)(const char *path).
   */
  FILE *(*open_late)(const char *path);
};

/**
 * The names, and what makes a text.
 */
static const char *const names[] = {"one", "two"};
static char* (*make_text)(size_t size) = NULL;
static char *(*make_other_text)(size_t size) = NULL;

/**
 * Make a text.
 */
typedef char* (*star_text_function)(int count);

/**
 * Make a text, with the star at the name.
 */
typedef char *(*star_late_function)(int count);

/**
 * Make a text, with the star at the name and no pointer to the function.
 */
typedef char *star_plain_function(int count);

/**
 * Give a name.
 *
 * @param const char *const *list
 *   The names.
 * @param size_t index
 *   Its place.
 *
 * @return const char*
 *   The name.
 */
static const char* right_name(const char *const *list, size_t index) {
  char *copy = malloc(2 * sizeof(*copy));
  size_t *numbers = calloc(index, sizeof(size_t));
  double share = 2.0 * scale(index) * (*make_number)(3);
  const char *(*late)(int count) = NULL;
  const char* (*early)(int count) = NULL;
  void* wrong = NULL;
  free(numbers);
  return list[index];
}

/**
 * Give all names.
 *
 * @return const char* const*
 *   The names.
 */
static const char* const* right_names(void) {
  return names;
}

/**
 * Give a list.
 *
 * @return struct star_box**
 *   The list.
 */
struct star_box** right_boxes(void) {
  return NULL;
}

/**
 * Give a name, with the star at the function.
 *
 * @return const char*
 *   The name.
 */
static const char *late_name(void) {
  return names[0];
}

/**
 * Give a name, with a space on both sides.
 *
 * @return const char*
 *   The name.
 */
static const char * lonely_name(void) {
  return names[0];
}

/**
 * Give a name, without a space.
 *
 * @return const char*
 *   The name.
 */
static const char*tight_name(void) {
  return names[0];
}

/**
 * Give all names, with only the first star at its type.
 *
 * @return const char* const*
 *   The names.
 */
static const char* const *half_names(void) {
  return names;
}

/**
 * Read a text, with its star at the type.
 *
 * @param const char* text
 *   The text.
 *
 * @return star_number*
 *   The number.
 */
star_number* read_number(const char* text) {
  return NULL;
}

/**
 * Call a function that makes a text.
 *
 * @param char* (*make)(int count)
 *   The function.
 * @param void *(*release)(void *text)
 *   The other one.
 *
 * @return int
 *   0.
 */
static int call_maker(char* (*make)(int count), void *(*release)(void *text)) {
  return 0;
}
