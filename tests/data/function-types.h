#ifndef FUNCTION_TYPES_H
#define FUNCTION_TYPES_H

typedef int (*more_run)(int a);
typedef int more_call(int a);
typedef int (*more_split)(
  int a
);
typedef int more_list[LIST_SIZE(3)];
typedef _Atomic(int) more_atomic;
typedef struct more_box { int (*run_inside)(int a); int size; } more_box;
typedef enum more_shade { MORE_LIGHT, MORE_DARK } more_shade;
typedef OTHER_TYPE(int) more_value;

typedef int (*run_function)(int a);
typedef int call_function(int a);
typedef int *pointer_function(int a);
typedef struct pair *(*pair_function)(void);
typedef const other_type (*other_function)(int a);
typedef int (*const const_function)(int a);
typedef int (*(*chain_function)(int a))(char b);
typedef int
  (*split_function)(
    int a,
    int (*inner_function)(int b)
  );
typedef int split_call
(
  int (*inner_call)(int b)
);
int plain_function(int (*inner_plain)(int b));
typedef int number;
int second_function(int a);
#endif // FUNCTION_TYPES_H
