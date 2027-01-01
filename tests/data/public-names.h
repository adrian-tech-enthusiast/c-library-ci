#ifndef PUBLIC_NAMES_H
#define PUBLIC_NAMES_H

/* What is right: the prefix, a struct that is the prefix itself, and what belongs to others. */
#define WORD_LIMIT 3
struct word { int count; };
struct word_list { struct item_of_others *first; struct others *second; };
struct word_item;
union word_value { int count; };
enum word_kind { WORD_SHORT, WORD_LONG = OTHER_LONG };
enum { WORD_FIRST, WORD_SECOND } word_places;
typedef size_t word_size;
typedef struct word_pair { int first; } word_two;
struct others* word_give(const struct more_of_others *from, enum kind_of_others kind);
static inline int word_count(void) {
  struct inside { int count; };
  if (INSIDE_OF_OTHERS) {
    enum { INSIDE };
  }
  return sizeof(struct inside);
}

/* What is wrong. */
struct after_a_function { int count; };
#define LIMIT 3
#define WORDLIMIT 3
#define WORD 3
#define small_limit 3
#ifndef SECOND_LIMIT
#define SECOND_LIMIT 2
#endif
#ifndef thirdLimit
#endif
int word(void);
struct wordy { int count; };
struct my_word { int count; };
struct item;
struct word_outer { struct inner { int count; } inner; enum { INNER_FIRST } place; };
union value { int count; };
enum kind { SHORT_KIND, WORD_KIND, LONG_KIND = (1, 2), word_small };
enum later;
enum { PLACE_ONE };
typedef size_t size_of_all;
typedef struct word_triple { int first; } triple;
typedef struct word_triple other_triple;
#endif // PUBLIC_NAMES_H
