#ifndef MORE_WRONG_NAMES_H
#define MORE_WRONG_NAMES_H

#include "camelCase.h"
#pragma omp Parallel
#warning Do notRead this.
#ifdef fromOutside
# define small_letters 1
#	define Mixed_Letters 2
#undef Mixed_Letters
#endif
#if defined(otherOutside) && \
  lineAfter > 1
#endif
#define LONG_MACRO(first) \
  innerName(first); \
  int NOT_FOLLOWED(int first)
#define HASHES(first, second) #first, betweenHashes, #second
#define HASH_LINE(first) \
  #pragma inTheMacro
#define LAST_MACRO int
#define allowed_macro 1

/* The macro before is no type for this name. */
NAME_AFTER_A_MACRO(int);

enum colour { RED = (1, 2), Green, BLUE = lower_value, other };
enum { FIRST_OF_NAMELESS, second_of_nameless };
enum Tint;
enum shade next_shade(enum colour Upper);
enum shade { LIGHT, DARK } SHADE;
int more_in_parentheses(enum { IN_PARENTHESES, after_a_comma } a);
enum shade one_shade;
struct after_an_enum { int small; };
union Both { int a; };
union both BOTH, OTHER;
struct pair *PAIR_POINTER;
struct pair **PAIR_POINTERS;
unsigned UNSIGNED_NAME;
signed SIGNED_NAME;
short SHORT_NAME;
long LONG_NAME;
float FLOAT_NAME;
void *VOID_NAME;
size_t SIZE_NAME;
typedef int NUMBER_TYPE;
NUMBER_TYPE HIDDEN_BY_A_TYPE;
const CONST_NAME = 1;
int value = WORD_IN_A_VALUE * OTHER_WORD;
char *text = "someText" 'x' SOME_FORMAT;
int first = PRId32 + PRIuFAST8 + SCNx64 + PRI_mixedName + PRI32x + notPRId32;
int _lower;
int __compilerName;
int _Reserved;
int number = 0xFFul + 1.5E3f + 12abCd;
int allowedName, ALLOWED_VALUE;

int more_sum(int a);
int most_sum(int a);
int *star_sum(int a);
struct pair tag_sum(int a);
int moresum(int a);
int old_more_sum(int a);
int (*in_parentheses)(int a);
int with_parameter(int parameter_call(int a));
static inline int more_twice(int a) {
  return called_inside(a) + (int)also_inside(a);
}
int after_braces(int a);
int more_repeated(int a), repeated_there(int a);
ALONE(int a);
int moresum(int a);
#endif // MORE_WRONG_NAMES_H
