#ifndef RULES_FOR_STATEMENTS_H
#define RULES_FOR_STATEMENTS_H

static int rules_body(void) {
  int inside = 3;
  return inside;
}

static inline int rules_inline_body(void) {
  int inside = 3;
  return inside;
}

inline static const char *rules_other_inline_body(void) {
  return NULL;
}

int rules_counter;
static const double rules_table[] = {1.0, 2.0};
int (*rules_hook)(void);
struct rules_pair rules_origin;
enum rules_shade {RULES_DARK, RULES_LIGHT} rules_current;
static int rules_result = rules_first(3);

extern int rules_shared;
extern int (*rules_shared_hook)(int);
struct rules_hidden;
struct rules_pair {
  int first;
  int (*run)(int);
};
enum rules_size {RULES_SMALL, RULES_LARGE};
typedef int (*rules_call)(int);
_Static_assert(sizeof(int) == 4, "An int has 32 bits.");

int rules_unnamed_int(int);
int rules_unnamed_text(const char *text, const char *);
int rules_unnamed_struct(struct rules_pair);
int rules_unnamed_long(unsigned long);
int rules_unnamed_type(rules_call);
int rules_unnamed_array(int [3]);
int rules_unnamed_function(int (*)(int));
extern int rules_unnamed_extern(const int);

int rules_named_int(int first);
int rules_named_text(const char *text, unsigned long length, ...);
int rules_named_struct(const struct rules_pair *first, struct rules_pair second);
int rules_named_type(rules_call call, _Atomic(int) count);
int rules_named_array(int values[], char *const names[3]);
int rules_named_function(int (*run)(int), int (*const other)(int, char *));
int rules_without_parameters(void);
int rules_old_form();

#endif // RULES_FOR_STATEMENTS_H
