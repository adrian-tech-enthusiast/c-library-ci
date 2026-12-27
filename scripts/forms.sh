#!/bin/bash
#
# @file forms.sh
# @brief Lists the forms in C files that have a plainer one.
#
# C can say many things in more than one way, and some of them hide what the
# code does: a comma between two calls, an && in place of an if, *(p + 1). The
# script looks at the words and the marks inside a statement; statements.sh
# looks at the statement as a whole. It prints each place with its file and line
# and what to write there, and ends with 1 when there is one.
#
# A form that gcc refuses with -pedantic-errors has no rule here, such as
# typeof and a ?: b.
#
# @usage
#   forms.sh include/*.h src/*.c

# Each byte is a character. So a letter such as é, outside a text and a comment,
# is two marks and no part of a name, and a space from outside ASCII is no space.
export LC_ALL=C;

UNDEF_PATTERN='^[[:space:]]*#[[:space:]]*undef[^A-Za-z]';
MACRO_LINE_PATTERN='^[[:space:]]*#[[:space:]]*(define|if|elif)[^A-Za-z]';
OCTAL_PATTERN='^0[0-9]+[uUlL]*$';
SMALL_SUFFIX_PATTERN='^(.*[0-9a-fA-F.])([uUlL]*[ul][uUlL]*)$';

# The words that the code does without, and why.
declare -A LEFT_OUT=(
  [volatile]='it is no lock. Threads need a mutex or an atomic variable.'
  [restrict]='gcc believes it without a check, so two blocks that overlap give wrong values.'
  [register]='the compiler knows better which values it keeps at hand.'
  [union]='reading another member than the one that was set gives a wrong value. Use a struct.'
);
# What gcc takes even when it is told to refuse everything outside C11.
for word in __attribute __attribute__ __asm __asm__ __typeof __typeof__ __extension__ __restrict __restrict__ \
  __volatile __volatile__ __inline __inline__ __const __const__ __auto_type __alignof __alignof__ __thread __int128; do
  LEFT_OUT[$word]='C11 does not have it.';
done;

# The functions of <math.h> and <ctype.h> that answer yes or no.
declare -A IS_C_QUESTION=();
for word in isfinite isinf isnan isnormal signbit isgreater isgreaterequal isless islessequal islessgreater isunordered \
  isalnum isalpha isblank iscntrl isdigit isgraph islower isprint ispunct isspace isupper isxdigit; do
  IS_C_QUESTION[$word]=1;
done;
# A question of the library's own has one of these words in its name.
QUESTION_PATTERN='(^|_)(is|are|has|have|can)(_|$)';
ANSWER_AFTER_PATTERN='^[!=]= (0|1|true|false)$';
ANSWER_BEFORE_PATTERN='^(0|1|true|false) [!=]=$';

# The words that stand for a type, so a pair of brackets around one is a cast.
declare -A TYPE_WORDS=(
  [void]=1 [char]=1 [short]=1 [int]=1 [long]=1 [float]=1 [double]=1 [signed]=1
  [unsigned]=1 [_Bool]=1 [bool]=1 [const]=1 [struct]=1 [enum]=1
);

# Find this script's folder, and load the functions.
script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/code.sh" || exit 1;
source "$scripts_path/side_by_side.sh" || exit 1;

# Function to report a word that the code does without.
#
# Arguments:
#   $1 - The word.
#   $2 - Its line.
#
# Usage:
#   check_word volatile 12;
check_word() {
  local word=$1;
  local line=$2;
  local reason=${LEFT_OUT[$word]:-};
  if [[ "$word" == '__builtin_'* || "$word" == '__sync_'* || "$word" == '__atomic_'* ]]; then
    reason='C11 does not have it.';
  fi;
  if [ -n "$reason" ]; then
    report "$line" "leave $word out: $reason";
  fi;
}

# Function to report a number that is easy to read wrong.
#
# Arguments:
#   $1 - The number.
#   $2 - Its line.
#
# Usage:
#   check_number 010 12;
check_number() {
  local number=$1;
  local line=$2;
  local suffix='';
  if [[ "$number" =~ $OCTAL_PATTERN ]]; then
    report "$line" "write $number without the 0 in front: with it, C reads the number in base 8.";
  fi;
  if [[ "$number" =~ $SMALL_SUFFIX_PATTERN ]]; then
    suffix=${BASH_REMATCH[2]};
    report "$line" "write the suffix in capitals: ${BASH_REMATCH[1]}${suffix^^}.";
  fi;
}

# Function to find each #undef, and the words and numbers of the #define and #if
# lines. The other rules don't look there.
#
# It splits these lines into tokens, so the tokens of the file are gone after it.
#
# Usage:
#   find_in_macros;
find_in_macros() {
  local index=0;
  local number=0;
  local line=0;
  SPLITS_DIRECTIVES=1;
  for index in "${!DIRECTIVE_TEXTS[@]}"; do
    if [[ "${DIRECTIVE_TEXTS[index]}" =~ $UNDEF_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'leave #undef out: a macro has one meaning in the whole file.';
    fi;
    if [[ ! "${DIRECTIVE_TEXTS[index]}" =~ $MACRO_LINE_PATTERN ]]; then
      continue;
    fi;
    mapfile -t FILE_LINES <<< "${DIRECTIVE_TEXTS[index]}";
    split_lines;
    for number in "${!TOKEN_KINDS[@]}"; do
      line=$((DIRECTIVE_LINES[index] + TOKEN_LINES[number] - 1));
      case "${TOKEN_KINDS[number]}" in
        word) check_word "${TOKEN_TEXTS[number]}" "$line" ;;
        number) check_number "${TOKEN_TEXTS[number]}" "$line" ;;
      esac;
    done;
  done;
  SPLITS_DIRECTIVES=0;
}

# Function to tell whether a pair of brackets is a cast, such as (const int *).
#
# Arguments:
#   $1 - The index of its ).
#
# Usage:
#   if is_cast 17; then
is_cast() {
  local end=$1;
  local index=0;
  local holds_type=1;
  if [ "${CODE_TEXTS[end - 1]}" = '*' ]; then
    return 0;
  fi;
  for ((index = PARTNERS[end] + 1; index < end; index++)); do
    if [ "${CODE_KINDS[index]}" != 'word' ]; then
      return 1;
    fi;
    if [[ -n "${TYPE_WORDS[${CODE_TEXTS[index]}]:-}" || "${CODE_TEXTS[index]}" == *'_t' ]]; then
      holds_type=0;
    fi;
  done;
  return "$holds_type";
}

# Function to tell whether a * multiplies: a value stands before it.
#
# Arguments:
#   $1 - The index of the *.
#
# Usage:
#   if is_product 17; then
is_product() {
  local before=$(($1 - 1));
  case "${CODE_KINDS[before]}" in
    number) return 0 ;;
    word)
      case "${CODE_TEXTS[before]}" in
        'return' | 'case' | 'else' | 'do' | 'sizeof') return 1 ;;
      esac;
      return 0;
      ;;
  esac;
  if [ "${CODE_TEXTS[before]}" = ')' ]; then
    # The type in sizeof(int) looks like a cast, but the whole is a number.
    case "${CODE_TEXTS[PARTNERS[before] - 1]}" in
      'sizeof' | '_Alignof') return 0 ;;
    esac;
    ! is_cast "$before";
    return;
  fi;
  [ "${CODE_TEXTS[before]}" = ']' ];
}

# Function to report the first of three * in a row.
#
# Arguments:
#   $1 - The index of a *.
#
# Usage:
#   check_levels 17;
check_levels() {
  local index=$1;
  if [ "${CODE_TEXTS[*]:index:3}" = '* * *' ]; then
    report "${CODE_LINES[index]}" 'use two levels of pointers at most: a struct gives the inner one a name.';
  fi;
}

# Function to report *(p + i), also with a cast in it: *(const int *)(p + i).
#
# Arguments:
#   $1 - The index of the *.
#
# Usage:
#   check_star 17;
check_star() {
  local star=$1;
  local start=$((star + 1));
  local index=0;
  while [ "${CODE_TEXTS[start]:-}" = '(' ] && is_cast "${PARTNERS[start]}"; do
    start=$((PARTNERS[start] + 1));
  done;
  if [ "${CODE_TEXTS[start]:-}" != '(' ] || is_product "$star"; then
    return;
  fi;
  for ((index = start + 1; index < PARTNERS[start]; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[' | '{') index=${PARTNERS[index]} ;;
      '+' | '-')
        report "${CODE_LINES[star]}" 'read the array with [i], not with *(p + i).';
        return;
        ;;
    esac;
  done;
}

# Function to report a condition that is only a number.
#
# Arguments:
#   $1 - The index of the if or while.
#
# Usage:
#   check_condition 17;
check_condition() {
  local index=$1;
  local value=${CODE_TEXTS[index + 2]:-};
  if [[ "${CODE_TEXTS[index + 1]:-}" != '(' || "${CODE_TEXTS[index + 3]:-}" != ')' ]]; then
    return;
  fi;
  if [[ "${CODE_TEXTS[index]}" == 'while' && ("$value" == '1' || "$value" == 'true') ]]; then
    report "${CODE_LINES[index]}" 'write for (;;) for a loop that ends inside.';
  elif [[ "${CODE_KINDS[index + 2]}" == 'number' || "$value" == 'true' || "$value" == 'false' ]]; then
    report "${CODE_LINES[index]}" "leave the condition out: $value never changes.";
  fi;
}

# Function to report a type name that hides a pointer. The type of a pointer to a
# function has brackets, and may have a name.
#
# Arguments:
#   $1 - The index of the typedef.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   check_typedef 12 17;
check_typedef() {
  local start=$1;
  local end=$2;
  local text=" ${CODE_TEXTS[*]:start:end - start} ";
  if [[ "$text" == *' * '* && "$text" != *' ( '* ]]; then
    report "${CODE_LINES[start]}" 'leave the * out of the typedef, and write it where the type is used.';
  fi;
}

# Function to report a field without a length, items[], at the end of a struct.
#
# Arguments:
#   $1 - The index of the [.
#   $2 - The index of the statement's first token.
#
# Usage:
#   check_length 17 12;
check_length() {
  local index=$1;
  local start=$2;
  if [[ "${PLACES[-1]}" == 'statement' && "${CODE_TEXTS[*]:index:3}" == '[ ] ;' && "${CODE_TEXTS[start]}" != 'extern' ]]; then
    report "${CODE_LINES[index]}" 'use a pointer to a block of its own: sizeof() leaves out a field without a length.';
  fi;
}

# Function to report a field that has only some bits. The : of a ?: comes after a ?,
# and the one of a label after a single word.
#
# Arguments:
#   $1 - The index of the :.
#   $2 - The index of the statement's first token.
#
# Usage:
#   check_colon 17 12;
check_colon() {
  local index=$1;
  local start=$2;
  local text=" ${CODE_TEXTS[*]:start:index - start} ";
  if [[ "${PLACES[-1]}" != 'statement' || "$text" == *' ? '* ]]; then
    return;
  fi;
  if [[ "$((index - start))" -gt 1 || -n "${TYPE_WORDS[${CODE_TEXTS[start]}]:-}" ]]; then
    report "${CODE_LINES[index]}" 'use a whole field: C leaves open where the bits of this one lie.';
  fi;
}

# Function to report the last else if of a chain that has no else.
#
# Arguments:
#   $1 - The index of the else.
#
# Usage:
#   check_else 17;
check_else() {
  local index=$1;
  local body=0;
  if [ "${CODE_TEXTS[*]:index + 1:2}" != 'if (' ]; then
    return;
  fi;
  body=$((PARTNERS[index + 2] + 1));
  if [ "${CODE_TEXTS[body]:-}" != '{' ]; then
    return;
  fi;
  if [ "${CODE_TEXTS[PARTNERS[body] + 1]:-}" != 'else' ]; then
    report "${CODE_LINES[index]}" 'end the chain with an else; when nothing is left to do there, a comment in it says why.';
  fi;
}

# Function to report a question, a function that answers yes or no, whose answer is
# compared with a number.
#
# Arguments:
#   $1 - The index of its name, which stands before a (.
#
# Usage:
#   check_question 17;
check_question() {
  local index=$1;
  local name=${CODE_TEXTS[index]};
  local after=$((PARTNERS[index + 1] + 1));
  local start=$index;
  if [[ -z "${IS_C_QUESTION[$name]:-}" && ! "$name" =~ $QUESTION_PATTERN ]]; then
    return;
  fi;

  # Go to the start of reader->rules.is_ready(3).
  while [[ "${CODE_TEXTS[start - 1]}" == '->' || "${CODE_TEXTS[start - 1]}" == '.' ]]; do
    start=$((start - 2));
  done;
  if [[ "${CODE_TEXTS[*]:after:2}" =~ $ANSWER_AFTER_PATTERN || "${CODE_TEXTS[*]:start - 2:2}" =~ $ANSWER_BEFORE_PATTERN ]]; then
    report "${CODE_LINES[index]}" "$name() answers yes or no: write $name(...) or !$name(...), without a comparison.";
  fi;
}

# Function to tell whether tokens are one test: at most one comparison, and nothing
# that && and || don't come after.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   if is_plain_test 12 15; then
is_plain_test() {
  local start=$1;
  local end=$2;
  local index=0;
  local comparison_count=0;
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[' | '{') index=${PARTNERS[index]} ;;
      '==' | '!=' | '<' | '>' | '<=' | '>=') comparison_count=$((comparison_count + 1)) ;;
      '&&' | '||' | '?' | ',' | '|' | '^' | '<<' | '>>' | '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=') return 1 ;;
      '&')
        # Before the first value or behind a mark, it gives an address.
        if [[ "$index" -gt "$start" && ("${CODE_KINDS[index - 1]}" != 'mark' || "${CODE_TEXTS[index - 1]}" == [\)\]]) ]]; then
          return 1;
        fi;
        ;;
    esac;
  done;
  [ "$comparison_count" -le 1 ];
}

# Function to report parentheses around one test beside an && or an ||.
#
# Arguments:
#   $1 - The index of the (.
#
# Usage:
#   check_parentheses 17;
check_parentheses() {
  local start=$1;
  local end=${PARTNERS[start]};
  local before=${CODE_TEXTS[start - 1]};
  local after=${CODE_TEXTS[end + 1]:-};
  if [[ "$before" != '&&' && "$before" != '||' && "$after" != '&&' && "$after" != '||' ]]; then
    return;
  fi;

  # With any other neighbour, such as a ! or an ==, the expression needs them.
  case "$before" in
    '(' | '{' | ';' | ',' | '=' | '?' | ':' | '&&' | '||' | 'return') ;;
    *) return ;;
  esac;
  case "$after" in
    ')' | '}' | ';' | ',' | '?' | ':' | '&&' | '||') ;;
    *) return ;;
  esac;
  if is_plain_test "$((start + 1))" "$end"; then
    report "${CODE_LINES[start]}" 'leave out the parentheses around this test: && and || come after it anyway.';
  fi;
}

# Function to add what an open bracket holds to PLACES: the values of a call or
# the parameters of a function (call), those of mkdir() (mode), the head of a for
# (for), an index, a list of values, or a part of an expression (group).
#
# Arguments:
#   $1 - The index of the bracket.
#
# Usage:
#   add_place 17;
add_place() {
  local index=$1;
  case "${CODE_TEXTS[index]}" in
    '[')
      PLACES+=(index);
      return;
      ;;
    '{')
      PLACES+=(list);
      return;
      ;;
  esac;
  case "${CODE_TEXTS[index - 1]}" in
    'for') PLACES+=(for) ;;
    'mkdir') PLACES+=(mode) ;;
    'if' | 'while' | 'switch' | 'return' | 'case') PLACES+=(group) ;;
    ')' | ']') PLACES+=(call) ;;
    [A-Za-z_]*) PLACES+=(call) ;;
    *) PLACES+=(group) ;;
  esac;
}

# Function to tell whether a statement declares something.
#
# Arguments:
#   $1 - The index of its first token.
#
# Usage:
#   if is_declaration 17; then
is_declaration() {
  local start=$1;
  if [[ "${CODE_KINDS[start]}" != 'word' || "${CODE_TEXTS[start]}" == 'return' || "${CODE_TEXTS[start]}" == 'else' ]]; then
    return 1;
  fi;

  # In "} first, second;", the type ends before the first name.
  if [[ "${CODE_KINDS[start + 1]}" == 'word' || "${CODE_TEXTS[start + 1]}" == '*' || "${CODE_TEXTS[start + 1]}" == ',' ]]; then
    return 0;
  fi;
  [ -n "${TYPE_WORDS[${CODE_TEXTS[start]}]:-}" ];
}

# Function to report a comma that joins two steps or two variables.
#
# Arguments:
#   $1 - The index of the comma.
#   $2 - The index of the statement's first token.
#
# Usage:
#   check_comma 17 12;
check_comma() {
  local index=$1;
  local start=$2;
  local line=${CODE_LINES[index]};
  case "${PLACES[-1]}" in
    call | mode | list) return ;;
  esac;
  ASSIGNMENT_COUNT=0;
  case "${PLACES[-1]}" in
    for)
      report "$line" 'write one step in each part of the for.';
      return;
      ;;
    statement)
      if is_declaration "$start"; then
        report "$line" 'declare one variable in each statement.';
        return;
      fi;
      ;;
  esac;
  report "$line" 'write two statements, without the comma between them.';
}

# Function to count an assignment, and to report one inside another step.
#
# Arguments:
#   $1 - The index of its mark.
#   $2 - The index of the statement's first token.
#
# Usage:
#   count_assignment 17 12;
count_assignment() {
  local index=$1;
  local first_word=${CODE_TEXTS[$2]};
  case "${PLACES[-1]}" in
    list) return ;;
    statement | for)
      ASSIGNMENT_COUNT=$((ASSIGNMENT_COUNT + 1));
      if [[ "$ASSIGNMENT_COUNT" -eq 1 && "$first_word" != 'return' ]]; then
        return;
      fi;
      ;;
    *)
      # statements.sh reports the one in a condition.
      if [[ "$first_word" == 'if' || "$first_word" == 'while' || "$first_word" == 'else' ]]; then
        return;
      fi;
      ;;
  esac;
  report "${CODE_LINES[index]}" 'set one variable in each statement, and nothing else.';
}

# Function to report a ?:, an && or an || whose value nobody takes.
#
# Arguments:
#   $1 - The index of its mark.
#   $2 - The index of the statement's first token.
#
# Usage:
#   check_choice 17 12;
check_choice() {
  local index=$1;
  local first_word=${CODE_TEXTS[$2]};
  if [[ "${PLACES[-1]}" != 'statement' || "$ASSIGNMENT_COUNT" -gt 0 ]]; then
    return;
  fi;
  if [[ "$first_word" != 'return' && "$first_word" != 'case' ]]; then
    report "${CODE_LINES[index]}" 'write an if: nobody takes the value of this ?:, && or ||.';
  fi;
}

# Function to check the words and the marks of a statement.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   check_statement 12 20;
check_statement() {
  local start=$1;
  local end=$2;
  local index=0;
  local text='';
  PLACES=(statement);
  ASSIGNMENT_COUNT=0;
  for ((index = start; index < end; index++)); do
    text=${CODE_TEXTS[index]};
    case "$text" in
      '[')
        check_length "$index" "$start";
        add_place "$index";
        ;;
      '(')
        check_parentheses "$index";
        add_place "$index";
        ;;
      '{') add_place "$index" ;;
      ')' | ']' | '}') unset 'PLACES[-1]' ;;
      ',') check_comma "$index" "$start" ;;
      ';') ASSIGNMENT_COUNT=0 ;;
      '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=') count_assignment "$index" "$start" ;;
      '?' | '&&' | '||') check_choice "$index" "$start" ;;
      '*')
        check_levels "$index";
        check_star "$index";
        ;;
      ':') check_colon "$index" "$start" ;;
      '...') report "${CODE_LINES[index]}" 'leave the ... out: gcc does not check what a caller gives there.' ;;
      'if' | 'while') check_condition "$index" ;;
      'typedef') check_typedef "$index" "$end" ;;
      'else') check_else "$index" ;;
      [0-9]* | .[0-9]*)
        # The mode of a folder is the one number that people write in base 8.
        if [ "${PLACES[-1]}" != 'mode' ]; then
          check_number "$text" "${CODE_LINES[index]}";
        fi;
        ;;
      [A-Za-z_]*)
        check_word "$text" "${CODE_LINES[index]}";
        if [ "${CODE_TEXTS[index + 1]}" = '(' ]; then
          check_question "$index";
        fi;
        ;;
    esac;
  done;
}

# Function to check one file, and to print its problems.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  local file=$1;
  local number=0;
  read_code "$file" || return 1;
  for number in "${!STATEMENT_STARTS[@]}"; do
    check_statement "${STATEMENT_STARTS[number]}" "${STATEMENT_ENDS[number]}";
  done;
  find_in_macros;
  print_problems "$file";
}

check_side_by_side check_file "$@";
print_results;
