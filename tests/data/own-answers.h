#ifndef OWN_ANSWERS_H
#define OWN_ANSWERS_H

/** How a call went. */
enum own_status {
  OWN_OK = 0,
  OWN_CLOSED = 1,
};

/** A function that the caller hands over. */
typedef enum own_status (*own_function)(const char *text);

/** Open. */
enum own_status own_open(const char *text);

/** Wrong: a caller reads this function too. */
static inline int own_length(const char *text) {
  (void)own_open(text);
  return 2;
}

#endif
