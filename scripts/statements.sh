#!/bin/bash
#
# +----------------------------------------------------------------------+
# | Copyright 2026 Adrián Morelos                                        |
# +----------------------------------------------------------------------+
# | This source file is subject to the Apache License 2.0 that is        |
# | bundled with this package in the file LICENSE, and is available      |
# | through the World Wide Web at                                        |
# | <https://www.apache.org/licenses/LICENSE-2.0>.                       |
# |                                                                      |
# | SPDX-License-Identifier: Apache-2.0                                  |
# +----------------------------------------------------------------------+
# | Author: Adrián Morelos <https://github.com/adrian-tech-enthusiast>   |
# +----------------------------------------------------------------------+

# @file statements.sh
# @brief Lists the statements of C files that are not written the family's way.
#
# Each line does one thing, and each function can be read in one pass. The
# script looks at what a statement does; style.sh looks at how a line is laid
# out. It prints each place with its file and line and what to write there, and
# ends with 1 when there is one.
#
# Each rule is a function, find_...(), which goes over the tokens of one file
# and reports what it finds. A helper gives its result in a variable, so that no
# rule starts a process. The text of a token is only ever compared.
#
# @usage
#   statements.sh include/*.h src/*.c
#   LONGEST_FUNCTION=20 statements.sh include/*.h src/*.c   # a smaller limit for the library
#   STATUS_HEADER=csv_status_codes.h statements.sh include/*.h   # where the statuses stand
#   ENUMS_WITHOUT_OK='csv_record_status' statements.sh include/*.h   # a status without an _OK

# Each byte is a character. So a letter such as é, outside a text and a comment,
# is two marks and no part of a name, and a space from outside ASCII is no space.
export LC_ALL=C;

MAX_BODY_LINES=50;   # The code lines of a function that still fit one screen.
LONGEST_FUNCTION=${LONGEST_FUNCTION:-$MAX_BODY_LINES};   # The same in src/ and include/.
STATUS_HEADER=${STATUS_HEADER:-};         # The header of include/ for the enums of the statuses.
ENUMS_WITHOUT_OK=${ENUMS_WITHOUT_OK:-};   # The statuses whose answers are all good ones.
MAX_LEVELS=3;        # The blocks inside one another that a reader can follow.
MAX_TESTS=3;         # The tests one condition can join without a name.

# The words a "(" can follow without being a call.
declare -A NOT_CALLS=(
  [if]=1 [for]=1 [while]=1 [switch]=1 [return]=1 [else]=1 [do]=1 [case]=1
  [sizeof]=1 [defined]=1 [_Alignof]=1 [_Alignas]=1 [_Atomic]=1 [_Generic]=1 [_Static_assert]=1
  [__attribute__]=1 [typeof]=1 [void]=1 [char]=1 [short]=1 [int]=1 [long]=1
  [float]=1 [double]=1 [signed]=1 [unsigned]=1 [_Bool]=1 [bool]=1 [const]=1
  [volatile]=1 [restrict]=1 [static]=1 [extern]=1 [inline]=1 [struct]=1
  [union]=1 [enum]=1
);
# What gives a larger block for an old one, which it frees only when it works. The block comes first.
RESIZING_FUNCTIONS='realloc reallocarray allocator_resize allocator_make_room';
# A name that stands for one value: a macro, a value of an enum, or a word of <stdbool.h>.
CONSTANT_PATTERN='^([A-Z][A-Z0-9_]*|true|false)$';
# A status of the library is an enum of include/ with such a name.
STATUS_NAME_PATTERN='_status$';
PUBLIC_PATH_PATTERN='(^|/)include/';
# A function of include/ with such a name ends the life of an object.
DESTROY_NAME_PATTERN='_destroy$';
# UINT64_C(1) writes a number; it does nothing.
NUMBER_MACRO_PATTERN='^U?INT(8|16|32|64|MAX)_C$';
SYSTEM_MACRO_PATTERN='^[[:space:]]*#[[:space:]]*define[[:space:]]+(_GNU_SOURCE|_DEFAULT_SOURCE|_BSD_SOURCE|_XOPEN_SOURCE)([^A-Za-z0-9_]|$)';
MACRO_WITH_PARAMETERS_PATTERN='^[[:space:]]*#[[:space:]]*define[[:space:]]+[A-Za-z0-9_]+\(';
INCLUDE_PATTERN='^[[:space:]]*#[[:space:]]*include';

# The numbers of <stdint.h>, <stddef.h>, <time.h> and <sys/types.h>.
NUMBER_TYPE_PATTERN='^(u?int(_least|_fast)?(8|16|32|64)_t|u?int(max|ptr)_t|s?size_t|ptrdiff_t|wchar_t|(time|clock|off|mode|pid|uid|gid)_t)$';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/code.sh" || exit 1;

# Function to report a run of tokens that takes several lines.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index of the last one.
#
# Usage:
#   check_run 12 20;
check_run() {
  local first_line=${CODE_LINES[$1]};
  local last_line=${CODE_LINES[$2]};
  local line=0;
  # A note beside a part of the statement keeps the parts apart.
  for ((line = first_line; line < last_line; line++)); do
    if [ -n "${NOTE_LINES[line]:-}" ]; then
      return;
    fi;
  done;
  if [ "$first_line" -ne "$last_line" ]; then
    report "$first_line" 'write the whole statement on one line.';
  fi;
}

# Function to report a { with something beside it that belongs on a line of its
# own.
#
# Arguments:
#   $1 - The index of the {.
#
# Usage:
#   check_brace 17;
check_brace() {
  local index=$1;
  local line=${CODE_LINES[index]};
  local end=${PARTNERS[index]};
  if [ "${CODE_LINES[index + 1]}" -ne "$line" ]; then
    return;
  fi;
  if [[ "${IS_LIST[index]}" -eq 1 && "${CODE_LINES[end]}" -ne "$line" ]]; then
    report "$line" 'write the list on one line, or each value on a line of its own.';
  elif [[ "${IS_LIST[index]}" -eq 0 && "${CODE_TEXTS[index + 1]}" != '}' ]]; then
    report "$line" 'put the body between { and }, on lines of its own.';
  fi;
}

# Function to find the statements, and the values of a list, that take several
# lines.
#
# A run is what has to stand on one line: a statement, the head of a block, or
# a value of a list.
#
# Usage:
#   find_split_lines;
find_split_lines() {
  local index=0;
  local text='';
  local start=$CODE_START;
  local ends_run=0;
  local depth=0;               # The ( and [ that are open.
  local level=0;               # All brackets that are open.
  local splits_values=(0);     # For each level, whether a comma ends a value of a list.
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_KINDS[index]}" != 'mark' ]; then
      continue;
    fi;
    text=${CODE_TEXTS[index]};
    ends_run=0;
    case "$text" in
      '(' | '[')
        depth=$((depth + 1));
        level=$((level + 1));
        splits_values[level]=0;
        ;;
      ')' | ']')
        depth=$((depth - 1));
        level=$((level - 1));
        ;;
      '{')
        level=$((level + 1));
        splits_values[level]=${IS_LIST[index]};
        ends_run=1;
        ;;
      '}') level=$((level - 1)) ;;
      ',') ends_run=${splits_values[level]} ;;
      ';')
        splits_values[level]=0;
        if [ "$depth" -eq 0 ]; then
          ends_run=1;
        fi;
        ;;
      ':')
        if [[ "${CODE_TEXTS[start]}" == 'case' || "${CODE_TEXTS[start]}" == 'default' ]]; then
          ends_run=1;
        fi;
        ;;
    esac;
    if [ "$ends_run" -eq 1 ]; then
      check_run "$start" "$index";
      start=$((index + 1));
    fi;
    if [ "$text" = '{' ]; then
      check_brace "$index";
    fi;
    if [ "$text" = '}' ]; then
      if [ "$index" -gt "$start" ]; then
        check_run "$start" "$((index - 1))";
      fi;
      # What follows on the same line belongs to the }, such as "} while (x);"
      # and "} default:". After a list the statement goes on in any case.
      start=$((index + 1));
      if [[ "${IS_LIST[PARTNERS[index]]}" -eq 1 || "${CODE_LINES[index + 1]:-0}" -eq "${CODE_LINES[index]}" ]]; then
        start=$index;
      fi;
    fi;
  done;
}

# Function to find where the body of a loop or a condition starts. It sets
# BODY_START to the index, or to 0 when the token starts neither.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   find_body_start 17;
find_body_start() {
  local index=$1;
  BODY_START=0;
  case "${CODE_TEXTS[index]}" in
    'if' | 'for' | 'while' | 'switch')
      if [ "${CODE_TEXTS[index + 1]}" = '(' ]; then
        BODY_START=$((PARTNERS[index + 1] + 1));
      fi;
      ;;
    'else' | 'do') BODY_START=$((index + 1)) ;;
  esac;
}

# Function to report a loop or a condition whose body has no { and stands on the
# next line.
#
# Arguments:
#   $1 - The index of a token.
#
# Usage:
#   check_body 17;
check_body() {
  local index=$1;
  local word=${CODE_TEXTS[index]};
  local first_text='';
  find_body_start "$index";
  if [ "$BODY_START" -eq 0 ]; then
    return;
  fi;
  first_text=${CODE_TEXTS[BODY_START]};
  if [[ "$first_text" == '{' || ("$word" == 'else' && "$first_text" == 'if') ]]; then
    return;
  fi;
  # The while of a do has no body.
  if [[ "$word" == 'while' && "${CODE_TEXTS[index - 1]}" == '}' ]]; then
    return;
  fi;
  if [ "${CODE_LINES[BODY_START]}" -gt "${CODE_LINES[BODY_START - 1]}" ]; then
    report "${CODE_LINES[index]}" 'put the body between { and }, on lines of its own.';
  fi;
}

# Function to find the lines with more than one statement, and the bodies
# without { }.
#
# Usage:
#   find_shared_lines;
find_shared_lines() {
  local number=0;
  local index=0;
  local end=0;
  local last_line=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    end=${STATEMENT_ENDS[number]};
    if [ "${CODE_TEXTS[end]}" = ';' ]; then
      if [ "${CODE_LINES[end]}" -eq "$last_line" ]; then
        report "$last_line" 'write one statement on each line.';
      fi;
      last_line=${CODE_LINES[end]};
    fi;
    for ((index = STATEMENT_STARTS[number]; index < end; index++)); do
      if [ "${CODE_KINDS[index]}" = 'word' ]; then
        check_body "$index";
      fi;
    done;
  done;
}

# Function to tell whether tokens are one variable and its ++ or --, and no more.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#   $3 - The index of the ++ or --, the only one.
#
# Usage:
#   if is_plain_step 12 14 13; then
is_plain_step() {
  local start=$1;
  local end=$2;
  local step=$3;
  local index=0;
  if [[ ("$step" -ne "$start" && "$step" -ne "$((end - 1))") || "${CODE_TEXTS[start]}" == 'return' ]]; then
    return 1;
  fi;
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[') index=${PARTNERS[index]} ;;
      '.' | '->' | '++' | '--') ;;
      *)
        if [ "${CODE_KINDS[index]}" != 'word' ]; then
          return 1;
        fi;
        ;;
    esac;
  done;
}

# Function to report the first ++ or -- of some tokens, unless it is all they do.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   check_steps 12 20;
check_steps() {
  local start=$1;
  local end=$2;
  local index=0;
  local first_step=0;
  local step_count=0;
  for ((index = start; index < end; index++)); do
    if [[ "${CODE_TEXTS[index]}" == '++' || "${CODE_TEXTS[index]}" == '--' ]]; then
      step_count=$((step_count + 1));
      if [ "$step_count" -eq 1 ]; then
        first_step=$index;
      fi;
    fi;
  done;
  if [ "$step_count" -eq 0 ]; then
    return;
  fi;
  if [ "$step_count" -eq 1 ] && is_plain_step "$start" "$end" "$first_step"; then
    return;
  fi;
  if [[ "${CODE_TEXTS[first_step - 2]}" == '*' || "${CODE_TEXTS[first_step - 1]}" == '*' ]]; then
    report "${CODE_LINES[first_step]}" 'read the array with [i]; don'\''t walk a pointer.';
  else
    report "${CODE_LINES[first_step]}" "put the ${CODE_TEXTS[first_step]} on a line of its own.";
  fi;
}

# Function to find each ++ or -- that isn't a statement, or the last part of a
# for.
#
# Usage:
#   find_steps;
find_steps() {
  local number=0;
  local start=0;
  local clause_starts=();
  local clause_ends=();
  local clause=0;
  local part=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    if [[ "${CODE_TEXTS[start]}" != 'for' || "${CODE_TEXTS[start + 1]}" != '(' ]]; then
      check_steps "$start" "${STATEMENT_ENDS[number]}";
      continue;
    fi;

    # The first two clauses are read whole, and the last one part by part.
    split_at "$((start + 2))" "${PARTNERS[start + 1]}" ';';
    clause_starts=("${PART_STARTS[@]}");
    clause_ends=("${PART_ENDS[@]}");
    for ((clause = 0; clause < 2 && clause < ${#clause_starts[@]}; clause++)); do
      check_steps "${clause_starts[clause]}" "${clause_ends[clause]}";
    done;
    split_at "${clause_starts[-1]}" "${clause_ends[-1]}" ',';
    for part in "${!PART_STARTS[@]}"; do
      check_steps "${PART_STARTS[part]}" "${PART_ENDS[part]}";
    done;
  done;
}

# Function to report an if or a while that sets a variable in its condition.
#
# Arguments:
#   $1 - The index of the if or while.
#
# Usage:
#   check_assignment 17;
check_assignment() {
  local condition=$1;
  local index=0;
  if [ "${CODE_TEXTS[condition + 1]}" != '(' ]; then
    return;
  fi;
  for ((index = condition + 2; index < PARTNERS[condition + 1]; index++)); do
    case "${CODE_TEXTS[index]}" in
      '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=')
        report "${CODE_LINES[condition]}" 'set the variable on the line before the condition.';
        return;
        ;;
    esac;
  done;
}

# Function to find each assignment in a condition.
#
# Usage:
#   find_assignments_in_conditions;
find_assignments_in_conditions() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" == 'if' || "${CODE_TEXTS[index]}" == 'while' ]]; then
      check_assignment "$index";
    fi;
  done;
}

# Function to find the calls. It sets CALL_NAMES[index] to the function's name
# for each ( that calls one.
#
# Usage:
#   find_call_names;
find_call_names() {
  local index=0;
  local name='';
  CALL_NAMES=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" != '(' || "${CODE_KINDS[index - 1]}" != 'word' ]]; then
      continue;
    fi;
    name=${CODE_TEXTS[index - 1]};
    if [[ -n "${NOT_CALLS[$name]:-}" || "$name" =~ $NUMBER_MACRO_PATTERN ]]; then
      continue;
    fi;
    # size_t (*next)(void) declares a pointer to a function.
    if [[ "${CODE_TEXTS[index + 1]}" == '*' && "${CODE_TEXTS[PARTNERS[index] + 1]}" == '(' ]]; then
      continue;
    fi;
    CALL_NAMES[index]=$name;
  done;
}

# Function to tell whether the result of a call goes where its first argument was, as in
# text = realloc(text, 20).
#
# Arguments:
#   $1 - The index of the ( of the call.
#
# Usage:
#   if loses_old_block 17; then
loses_old_block() {
  local index=$1;
  local equals=$((index - 2));
  local length=0;
  local offset=0;
  split_at "$((index + 1))" "${PARTNERS[index]}" ',';
  length=$((PART_ENDS[0] - PART_STARTS[0]));
  if [[ "${CODE_TEXTS[equals]}" != '=' || "$((equals - length))" -lt "$CODE_START" ]]; then
    return 1;
  fi;
  for ((offset = 0; offset < length; offset++)); do
    if [ "${CODE_TEXTS[equals - length + offset]}" != "${CODE_TEXTS[PART_STARTS[0] + offset]}" ]; then
      return 1;
    fi;
  done;
}

# Function to find each call inside another call, and each call for a larger block that loses the
# old one when it fails.
#
# Usage:
#   find_calls;
find_calls() {
  local calls=();
  local number=0;
  local inner=0;
  local index=0;
  local name='';
  find_call_names;
  calls=("${!CALL_NAMES[@]}");
  for number in "${!calls[@]}"; do
    index=${calls[number]};
    name=${CALL_NAMES[index]};
    if [[ " $RESIZING_FUNCTIONS " == *" $name "* ]] && loses_old_block "$index"; then
      report "${CODE_LINES[index]}" "keep the old pointer until $name() has worked: give the result another name.";
    fi;

    # The calls that start before this one ends are inside it.
    for ((inner = number + 1; inner < ${#calls[@]} && calls[inner] < PARTNERS[index]; inner++)); do
      report "${CODE_LINES[calls[inner]]}" "call ${CALL_NAMES[calls[inner]]}() on a line of its own, not inside $name().";
    done;
  done;
}

# Function to report a function with too many lines, or with too many blocks
# inside one another.
#
# Arguments:
#   $1 - The index of its name.
#   $2 - The index of its {.
#   $3 - The index of its }.
#   $4 - How many lines of code it may have.
#
# Usage:
#   check_function 12 17 90 50;
check_function() {
  local name=$1;
  local start=$2;
  local end=$3;
  local most_lines=$4;
  local title="${CODE_TEXTS[name]}()";
  local last_line=${CODE_LINES[start]};
  local line_count=0;
  local level=0;
  local index=0;
  for ((index = start + 1; index < end; index++)); do
    # Count each line with code between the lines of the braces.
    if [[ "${CODE_LINES[index]}" -ne "$last_line" && "${CODE_LINES[index]}" -ne "${CODE_LINES[end]}" ]]; then
      line_count=$((line_count + 1));
      last_line=${CODE_LINES[index]};
    fi;
    if [[ "${CODE_TEXTS[index]}" == '{' && "${IS_LIST[index]}" -eq 0 ]]; then
      level=$((level + 1));
      if [ "$level" -eq "$((MAX_LEVELS + 1))" ]; then
        report "${CODE_LINES[index]}" "$title has more than $MAX_LEVELS blocks inside one another; move the inner one into a function.";
      fi;
    elif [[ "${CODE_TEXTS[index]}" == '}' && "${IS_LIST[PARTNERS[index]]}" -eq 0 ]]; then
      level=$((level - 1));
    fi;
  done;
  if [ "$line_count" -gt "$most_lines" ]; then
    report "${CODE_LINES[name]}" "$title has $line_count lines of code; split it, at most $most_lines.";
  fi;
}

# Function to find the end of what a return gives, when that is a text or a constant, and nothing
# that is worked out: texts side by side, a number, a character, or a name in capital letters. It
# sets ANSWER_END to the index behind it, where the semicolon of the return has to stand. For
# anything else, that is the index behind the word return.
#
# Arguments:
#   $1 - The index of the return.
#
# Usage:
#   skip_answer 17;
skip_answer() {
  local index=$(($1 + 1));
  if [ "${CODE_KINDS[index]}" = 'string' ]; then
    while [ "${CODE_KINDS[index]}" = 'string' ]; do
      index=$((index + 1));
    done;
  elif [[ "${CODE_TEXTS[index]}" == '-' && "${CODE_KINDS[index + 1]}" == 'number' ]]; then
    index=$((index + 2));
  elif [[ "${CODE_KINDS[index]}" == 'number' || "${CODE_KINDS[index]}" == 'character' || "${CODE_TEXTS[index]}" =~ $CONSTANT_PATTERN ]]; then
    index=$((index + 1));
  fi;
  ANSWER_END=$index;
}

# Function to tell whether a function is only a list: its body is one switch, and each case has
# nothing but one return with a text or a constant. The sentences of the statuses are such a
# list. It grows with what it names, and it reads as easily with 40 lines as with 10.
#
# Arguments:
#   $1 - The index of its {.
#   $2 - The index of its }.
#
# Usage:
#   if is_list_of_answers 17 90; then
is_list_of_answers() {
  local start=$1;
  local end=$2;
  local index=0;
  if [ "${CODE_TEXTS[start + 1]}" != 'switch' ]; then
    return 1;
  fi;
  # Behind the brackets of the switch stands its {. Its } is the last thing of the function, or
  # the first thing that is no part of a list.
  index=$((PARTNERS[start + 2] + 2));
  while [ "$index" -lt "$((end - 1))" ]; do
    case "${CODE_TEXTS[index]}" in
      'case' | 'default')
        while [ "${CODE_TEXTS[index]}" != ':' ]; do
          index=$((index + 1));
        done;
        index=$((index + 1));
        ;;
      'return')
        skip_answer "$index";
        index=$ANSWER_END;
        ;;
      ';') index=$((index + 1)) ;;
      *) return 1 ;;
    esac;
  done;
}

# Function to find what makes a function too much to read in one pass. The limit of
# the library isn't the one of its tests: a table of cases is long, and easy to read.
# So is a function that is only a list, which keeps the limit of the tests in the library too.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_long_functions src/csv.c;
find_long_functions() {
  local file=$1;
  local number=0;
  local library_lines=$MAX_BODY_LINES;
  local most_lines=0;
  if [[ "$file" =~ $LIBRARY_PATH_PATTERN ]]; then
    library_lines=$LONGEST_FUNCTION;
  fi;
  for number in "${!FUNCTION_NAMES[@]}"; do
    most_lines=$library_lines;
    if is_list_of_answers "${FUNCTION_STARTS[number]}" "${FUNCTION_ENDS[number]}"; then
      most_lines=$MAX_BODY_LINES;
    fi;
    check_function "${FUNCTION_NAMES[number]}" "${FUNCTION_STARTS[number]}" "${FUNCTION_ENDS[number]}" "$most_lines";
  done;
}

# Function to tell whether a token is in a function that only gives the answer to
# a question: one or two statements, and each returns.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   if is_in_predicate 17; then
is_in_predicate() {
  local place=$1;
  local number=0;
  local index=0;
  local return_count=0;
  local end_count=0;
  for number in "${!FUNCTION_STARTS[@]}"; do
    if [[ "${FUNCTION_STARTS[number]}" -ge "$place" || "${FUNCTION_ENDS[number]}" -le "$place" ]]; then
      continue;
    fi;
    for ((index = FUNCTION_STARTS[number] + 1; index < FUNCTION_ENDS[number]; index++)); do
      case "${CODE_TEXTS[index]}" in
        'for' | 'while' | 'switch' | 'else' | 'do') return 1 ;;
        'return') return_count=$((return_count + 1)) ;;
        ';') end_count=$((end_count + 1)) ;;
      esac;
    done;
  done;
  [[ "$end_count" -ge 1 && "$end_count" -le 2 && "$return_count" -eq "$end_count" ]];
}

# Function to find the statements that join too many tests or choices.
#
# Usage:
#   find_crowded_statements;
find_crowded_statements() {
  local number=0;
  local index=0;
  local start=0;
  local test_count=0;
  local choice_count=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    test_count=1;
    choice_count=0;
    for ((index = start; index < STATEMENT_ENDS[number]; index++)); do
      case "${CODE_TEXTS[index]}" in
        '&&' | '||') test_count=$((test_count + 1)) ;;
        '?') choice_count=$((choice_count + 1)) ;;
      esac;
    done;
    if [ "$test_count" -gt "$MAX_TESTS" ] && ! is_in_predicate "$start"; then
      report "${CODE_LINES[start]}" "the statement joins $test_count tests; move them into a function with a name, at most $MAX_TESTS.";
    fi;
    if [ "$choice_count" -gt 1 ]; then
      report "${CODE_LINES[start]}" 'one ?: stands inside another; give the inner choice a name, or use an if.';
    fi;
  done;
}

# Function to tell whether a variable gets another value at one of its places.
#
# Arguments:
#   $1 - The index of its name there.
#
# Usage:
#   if is_changed 17; then
is_changed() {
  local index=$1;
  case "${CODE_TEXTS[index - 1]}" in
    '.' | '->') return 1 ;;
    '++' | '--') return 0 ;;
  esac;
  if [ "${CODE_KINDS[index - 1]}" = 'word' ]; then
    # A type stands there: this declares another variable with the same name.
    return 1;
  fi;
  case "${CODE_TEXTS[index + 1]}" in
    '++' | '--') return 0 ;;
    '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=')
      # *name = 3 changes what the pointer shows, not the pointer.
      [ "${CODE_TEXTS[index - 1]}" != '*' ];
      return;
      ;;
  esac;
  return 1;
}

# Function to report each place where one of the variables in IS_WATCHED gets
# another value.
#
# Arguments:
#   $1 - The index of the first token to look at.
#   $2 - The index after the last one.
#   $3 - What to write there.
#
# Usage:
#   report_changes 17 90 'give the new value a name of its own.';
report_changes() {
  local start=$1;
  local end=$2;
  local problem=$3;
  local index=0;
  for ((index = start; index < end; index++)); do
    if [[ "${CODE_KINDS[index]}" == 'word' && -n "${IS_WATCHED[${CODE_TEXTS[index]}]:-}" ]] && is_changed "$index"; then
      report "${CODE_LINES[index]}" "$problem";
    fi;
  done;
}

# Function to find each parameter that gets another value in its function.
#
# Usage:
#   find_changed_parameters;
find_changed_parameters() {
  local number=0;
  local open=0;
  local part=0;
  local -A IS_WATCHED=();
  for number in "${!FUNCTION_NAMES[@]}"; do
    open=$((FUNCTION_NAMES[number] + 1));
    split_at "$((open + 1))" "${PARTNERS[open]}" ',';
    IS_WATCHED=();
    for part in "${!PART_STARTS[@]}"; do
      read_parameter "${PART_STARTS[part]}" "${PART_ENDS[part]}";
      if [ -n "$PARAMETER_NAME" ]; then
        IS_WATCHED[$PARAMETER_NAME]=1;
      fi;
    done;
    report_changes "${FUNCTION_STARTS[number]}" "${FUNCTION_ENDS[number]}" 'give the new value a name of its own: a parameter keeps the value of the caller.';
  done;
}

# Function to find each for that also changes its counter in the body.
#
# Usage:
#   find_changed_counters;
find_changed_counters() {
  local number=0;
  local start=0;
  local head_end=0;
  local index=0;
  local -A IS_WATCHED=();
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    if [[ "${CODE_TEXTS[start]}" != 'for' || "${CODE_TEXTS[STATEMENT_ENDS[number]]}" != '{' ]]; then
      continue;
    fi;
    head_end=${PARTNERS[start + 1]};
    split_at "$((start + 2))" "$head_end" ';';
    IS_WATCHED=();
    for ((index = PART_STARTS[-1]; index < head_end; index++)); do
      if [ "${CODE_KINDS[index]}" = 'word' ] && is_changed "$index"; then
        IS_WATCHED[${CODE_TEXTS[index]}]=1;
      fi;
    done;
    report_changes "$((head_end + 1))" "${PARTNERS[head_end + 1]}" 'change the counter only in the head of the for, or write a while.';
  done;
}

# Function to tell whether a static variable is a constant. The const of what a
# pointer shows isn't enough: the pointer needs one of its own.
#
# Arguments:
#   $1 - The index of the static.
#
# Usage:
#   if is_constant 17; then
is_constant() {
  local index=$1;
  local answer=1;
  while true; do
    index=$((index + 1));
    case "${CODE_TEXTS[index]:-;}" in
      '=' | '[' | ')' | ';') return "$answer" ;;
      '*') answer=1 ;;
      'const') answer=0 ;;
    esac;
  done;
}

# Function to tell whether a word is part of the type of a number.
#
# Arguments:
#   $1 - The word.
#
# Usage:
#   if is_number_word size_t; then
is_number_word() {
  local word=$1;
  # The empty word is the one before the first word of the file.
  case "$word" in
    '' | 'void') return 1 ;;
  esac;
  [[ -n "${IS_TYPE_WORD[$word]:-}" || "$word" =~ $NUMBER_TYPE_PATTERN ]];
}

# Function to find the type around a const, when it is the type of a number or of an
# enum. It sets TYPE_START and TYPE_END to its first index and to the one after its
# last. They are the same when there is no such type.
#
# Arguments:
#   $1 - The index of the const.
#
# Usage:
#   find_number_type 17;
find_number_type() {
  local index=$1;
  local start=$index;
  local end=$((index + 1));
  local holds_number=0;
  while true; do
    if is_number_word "${CODE_TEXTS[start - 1]}"; then
      start=$((start - 1));
    elif [ "${CODE_TEXTS[start - 2]}" = 'enum' ]; then
      start=$((start - 2));
    else
      break;
    fi;
    holds_number=1;
  done;
  while true; do
    if [ "${CODE_TEXTS[end]}" = 'const' ]; then
      end=$((end + 1));
      continue;
    fi;
    if is_number_word "${CODE_TEXTS[end]}"; then
      end=$((end + 1));
    elif [ "${CODE_TEXTS[end]}" = 'enum' ]; then
      end=$((end + 2));
    else
      break;
    fi;
    holds_number=1;
  done;
  TYPE_START=$start;
  TYPE_END=$end;
  if [ "$holds_number" -eq 0 ]; then
    TYPE_END=$start;
  fi;
}

# Function to tell whether a token is in the body of a function.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   if is_in_function 17; then
is_in_function() {
  local index=$1;
  local number=0;
  for number in "${!FUNCTION_STARTS[@]}"; do
    if [[ "${FUNCTION_STARTS[number]}" -lt "$index" && "$index" -lt "${FUNCTION_ENDS[number]}" ]]; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to report a const that stands before a number of a function: a variable or
# a parameter. A pointer, a table and a field aren't numbers of a function.
#
# Arguments:
#   $1 - The index of the const.
#
# Usage:
#   check_const 17;
check_const() {
  local index=$1;
  local before='';
  find_number_type "$index";
  if [[ "$TYPE_END" -eq "$TYPE_START" || "${CODE_KINDS[TYPE_END]}" != 'word' ]]; then
    return;
  fi;
  case "${CODE_TEXTS[TYPE_END + 1]}" in
    '=' | ';' | ',' | ')') ;;
    *) return ;;
  esac;
  before=${CODE_TEXTS[TYPE_START - 1]};
  if [[ "$before" == ',' || ("$before" == '(' && "${CODE_TEXTS[TYPE_START - 2]}" != 'for') ]]; then
    report "${CODE_LINES[index]}" 'leave out the const: the function has a copy of the number, so a caller loses nothing.';
  elif [[ "$before" != 'static' && "$before" != 'extern' ]] && is_in_function "$index"; then
    report "${CODE_LINES[index]}" 'leave out the const: a local number needs none.';
  fi;
}

# Function to find each const before a number that is a variable or a parameter of a
# function.
#
# Usage:
#   find_needless_consts;
find_needless_consts() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" = 'const' ]; then
      check_const "$index";
    fi;
  done;
}

# Function to find each variable of the library that keeps its value from one call
# of a function to the next. A test may have one, such as the counter of its blocks.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_static_variables src/csv.c;
find_static_variables() {
  local file=$1;
  local number=0;
  local index=0;
  if [[ ! "$file" =~ $LIBRARY_PATH_PATTERN ]]; then
    return;
  fi;
  for number in "${!FUNCTION_STARTS[@]}"; do
    for ((index = FUNCTION_STARTS[number]; index < FUNCTION_ENDS[number]; index++)); do
      if [ "${CODE_TEXTS[index]}" = 'static' ] && ! is_constant "$index"; then
        report "${CODE_LINES[index]}" 'leave out the static, or make the variable const: it keeps its value from one call to the next.';
      fi;
    done;
  done;
}

# Function to check what stands in the brackets of a function that a header
# declares.
#
# Arguments:
#   $1 - The index of the (.
#
# Usage:
#   check_parameter_names 17;
check_parameter_names() {
  local open=$1;
  local end=${PARTNERS[open]};
  local part=0;
  if [[ "${CODE_TEXTS[*]:open:3}" == '( void )' || "$end" -eq "$((open + 1))" ]]; then
    return;
  fi;
  split_at "$((open + 1))" "$end" ',';
  for part in "${!PART_STARTS[@]}"; do
    read_parameter "${PART_STARTS[part]}" "${PART_ENDS[part]}";
    if [[ -z "$PARAMETER_NAME" && "${CODE_TEXTS[PART_STARTS[part]]}" != '...' ]]; then
      report "${CODE_LINES[PART_STARTS[part]]}" 'give each parameter a name.';
    fi;
  done;
}

# Function to check a statement of a header that stands outside every { }: it
# declares something, and holds no variable.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   check_declaration 12 20;
check_declaration() {
  local start=$1;
  local end=$2;
  local index=0;
  # The brackets of an attribute in front have no parameters.
  if [ "${CODE_TEXTS[start]}" = '__attribute__' ]; then
    start=$((PARTNERS[start + 1] + 1));
  fi;
  case "${CODE_TEXTS[start]}" in
    'typedef' | '_Static_assert') return ;;
    'struct' | 'union' | 'enum')
      # struct name; and enum name {...}; declare a type.
      if [[ "$((end - start))" -eq 2 || "${CODE_TEXTS[start + 2]}" == '{' && "${PARTNERS[start + 2]}" -eq "$((end - 1))" ]]; then
        return;
      fi;
      ;;
  esac;
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '=') break ;;
      '(')
        if [ "${CODE_TEXTS[index + 1]}" != '*' ]; then
          check_parameter_names "$index";
          return;
        fi;
        break;
        ;;
    esac;
  done;
  if [ "${CODE_TEXTS[start]}" != 'extern' ]; then
    report "${CODE_LINES[start]}" 'move the variable into a source: each file that includes the header gets one of its own.';
  fi;
}

# Function to tell whether a function is inline, which has its body in a header.
#
# Arguments:
#   $1 - The index of its name.
#
# Usage:
#   if is_inline 17; then
is_inline() {
  local index=$1;
  while [[ "${CODE_KINDS[index]}" == 'word' || "${CODE_TEXTS[index]}" == '*' ]]; do
    if [ "${CODE_TEXTS[index]}" = 'inline' ]; then
      return 0;
    fi;
    index=$((index - 1));
  done;
  return 1;
}

# Function to find what doesn't belong into a header: the body of a function that
# isn't inline, a variable, and a parameter without a name.
#
# Usage:
#   find_header_code;
find_header_code() {
  local number=0;
  local block_end=0;
  local end=0;
  for number in "${!FUNCTION_NAMES[@]}"; do
    if ! is_inline "${FUNCTION_NAMES[number]}"; then
      report "${CODE_LINES[FUNCTION_NAMES[number]]}" 'move the body into a source: each file that includes the header gets one of its own.';
    fi;
  done;
  for number in "${!STATEMENT_STARTS[@]}"; do
    end=${STATEMENT_ENDS[number]};
    if [ "${STATEMENT_STARTS[number]}" -lt "$block_end" ]; then
      continue;
    fi;
    if [ "${CODE_TEXTS[end]}" = '{' ]; then
      block_end=${PARTNERS[end]};
      continue;
    fi;
    check_declaration "${STATEMENT_STARTS[number]}" "$end";
  done;
}

# Function to find what each function calls among the functions of the same file. It sets
# FUNCTION_NUMBERS[name], and CALLED_NUMBERS[number] to a list such as " 2 5 ".
#
# Usage:
#   find_inner_calls;
find_inner_calls() {
  local number=0;
  local index=0;
  local called='';
  FUNCTION_NUMBERS=();
  CALLED_NUMBERS=();
  for number in "${!FUNCTION_NAMES[@]}"; do
    FUNCTION_NUMBERS[${CODE_TEXTS[FUNCTION_NAMES[number]]}]=$number;
  done;
  for number in "${!FUNCTION_NAMES[@]}"; do
    CALLED_NUMBERS[number]=' ';
    for ((index = FUNCTION_STARTS[number]; index < FUNCTION_ENDS[number]; index++)); do
      if [ "${CODE_KINDS[index]}" = 'word' ]; then
        called=${FUNCTION_NUMBERS[${CODE_TEXTS[index]}]:-};
        CALLED_NUMBERS[number]+="${called:+$called }";
      fi;
    done;
  done;
}

# Function to tell whether two functions call each other, on their own or through others.
#
# Arguments:
#   $1 - The number of the one that comes first in the file.
#   $2 - The number of the other one.
#
# Usage:
#   if is_circle 2 5; then
is_circle() {
  local first=$1;
  local second=$2;
  local number=0;
  local called=0;
  local waiting=("$second");
  local -A is_seen=();
  if [[ "${CALLED_NUMBERS[first]}" != *" $second "* ]]; then
    return 1;
  fi;
  while [ "${#waiting[@]}" -gt 0 ]; do
    number=${waiting[-1]};
    unset 'waiting[-1]';
    if [ "$number" -eq "$first" ]; then
      return 0;
    fi;
    for called in ${CALLED_NUMBERS[number]}; do
      if [ -z "${is_seen[$called]:-}" ]; then
        is_seen[$called]=1;
        waiting+=("$called");
      fi;
    done;
  done;
  return 1;
}

# Function to check the prototype of a static function. Only two functions that call
# each other need one: neither of them can stand above the other.
#
# Arguments:
#   $1 - The index of the function's name.
#
# Usage:
#   check_prototype 17;
check_prototype() {
  local index=$1;
  local name=${CODE_TEXTS[index]};
  local own_number='';
  local number=0;
  if [ "${#FUNCTION_NUMBERS[@]}" -eq 0 ]; then
    find_inner_calls;
  fi;
  own_number=${FUNCTION_NUMBERS[$name]:-0};
  for ((number = 0; number < own_number; number++)); do
    if is_circle "$number" "$own_number"; then
      return;
    fi;
  done;
  report "${CODE_LINES[index]}" "leave the prototype out, and write $name() above the functions that call it.";
}

# Function to find each prototype of a static function that stands in its way.
#
# Usage:
#   find_prototypes;
find_prototypes() {
  local number=0;
  local index=0;
  local end=0;
  declare -gA FUNCTION_NUMBERS=();
  for number in "${!STATEMENT_STARTS[@]}"; do
    index=${STATEMENT_STARTS[number]};
    end=${STATEMENT_ENDS[number]};
    if [[ "${CODE_TEXTS[index]}" != 'static' || "${CODE_TEXTS[end]}" != ';' || "${CODE_TEXTS[end - 1]}" != ')' ]]; then
      continue;
    fi;
    while [[ "${CODE_KINDS[index]}" == 'word' || "${CODE_TEXTS[index]}" == '*' ]]; do
      index=$((index + 1));
    done;
    # A variable has an = there, or a (*.
    if [[ "${CODE_TEXTS[index]}" == '(' && "${PARTNERS[index]}" -eq "$((end - 1))" ]]; then
      check_prototype "$((index - 1))";
    fi;
  done;
}

# Function to tell whether a parameter lets the function change what it points to. A
# FILE is left out: C has no function that takes a const one.
#
# Arguments:
#   $1 - The index of the parameter's first token.
#   $2 - The index after the last one.
#
# Usage:
#   if lets_change 12 15; then
lets_change() {
  local start=$1;
  local end=$2;
  local text=" ${CODE_TEXTS[*]:start:end - start} ";
  if [[ "$text" == *' FILE '* || "$text" == *' ( '* ]]; then
    return 1;
  fi;
  if [[ "$text" != *' * '* && "$text" != *' [ '* ]]; then
    return 1;
  fi;

  # In "int *const place", only the pointer is const.
  text=${text%' * '*};
  [[ "$text" != *' const'* ]];
}

# Function to find each question of the library, a function that answers yes or no, that
# could change something: what it gets a pointer to is not const. A parameter such as place_out
# is there for the answer's place, and may take it.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_changing_questions src/csv.c;
find_changing_questions() {
  local file=$1;
  local index=0;
  local name='';
  local part=0;
  if [[ ! "$file" =~ $LIBRARY_PATH_PATTERN ]]; then
    return;
  fi;
  for index in "${FUNCTION_NAMES[@]}"; do
    name=${CODE_TEXTS[index]};
    if [[ ! "$name" =~ $QUESTION_PATTERN ]]; then
      continue;
    fi;
    split_at "$((index + 2))" "${PARTNERS[index + 1]}" ',';
    for part in "${!PART_STARTS[@]}"; do
      if lets_change "${PART_STARTS[part]}" "${PART_ENDS[part]}"; then
        read_parameter "${PART_STARTS[part]}" "${PART_ENDS[part]}";
        if [[ "$PARAMETER_NAME" != *_out ]]; then
          report "${CODE_LINES[index]}" "$name() answers yes or no, and changes nothing: make what $PARAMETER_NAME points to const. Only a parameter such as place_out takes something back.";
        fi;
      fi;
    done;
  done;
}

# Function to check the first value of a status. It says that it worked, and its number is
# written out, as in CSV_OK = 0. So the 0 of a status is never a failure, in no library. A status
# whose answers are all good ones has no such value, and library.conf names it.
#
# Arguments:
#   $1 - The index of the word enum.
#
# Usage:
#   check_first_value 17;
check_first_value() {
  local index=$1;
  local name=${CODE_TEXTS[index + 1]};
  local first=${CODE_TEXTS[index + 3]};
  local starts_with_ok=1;
  # The number stands behind the name and its =.
  if [[ "$first" != *_OK || "${CODE_TEXTS[index + 5]}" != '0' ]]; then
    starts_with_ok=0;
  fi;
  if [[ " $ENUMS_WITHOUT_OK " != *" $name "* ]]; then
    if [ "$starts_with_ok" -eq 0 ]; then
      report "${CODE_LINES[index]}" "enum $name starts with $first: the first value of a status says that it worked, and has its number, as in CSV_OK = 0. When every answer is a good one, name the enum in STATUS_WITHOUT_OK, in library.conf.";
    fi;
    return;
  fi;
  if [ "$starts_with_ok" -eq 1 ]; then
    report "${CODE_LINES[index]}" "enum $name starts with $first = 0: take it out of STATUS_WITHOUT_OK, in library.conf.";
  fi;
}

# Function to hold the rules for the statuses of a library: the enums of include/ whose name
# ends in _status. Each one stands in the header of the statuses, so that a caller finds every
# answer in one place, and starts with its _OK.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_statuses include/csv_status_codes.h;
find_statuses() {
  local file=$1;
  local index=0;
  if [[ ! "$file" =~ $PUBLIC_PATH_PATTERN ]]; then
    return;
  fi;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" != 'enum' || "${CODE_TEXTS[index + 2]}" != '{' || ! "${CODE_TEXTS[index + 1]}" =~ $STATUS_NAME_PATTERN ]]; then
      continue;
    fi;
    if [[ -n "$STATUS_HEADER" && "${file##*/}" != "$STATUS_HEADER" ]]; then
      report "${CODE_LINES[index]}" "enum ${CODE_TEXTS[index + 1]} is a status: define it in include/$STATUS_HEADER, where a caller finds every answer of the library.";
    fi;
    check_first_value "$index";
  done;
}

# Function to find each function of include/ that ends the life of an object, and takes the
# object itself: void matrix_destroy(struct matrix *matrix). The caller's variable still holds the
# address afterwards, and a second call works on memory that is gone. With the address of that
# variable, the function sets it to NULL. The name of the parameter stands right behind the two
# stars, so "struct matrix **const matrix" is reported too.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_destroy_functions include/matrix.h;
find_destroy_functions() {
  local file=$1;
  local index=0;
  local end=0;
  if [[ ! "$file" =~ $PUBLIC_PATH_PATTERN ]]; then
    return;
  fi;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ ! "${CODE_TEXTS[index]}" =~ $DESTROY_NAME_PATTERN || "${CODE_TEXTS[index + 1]}" != '(' ]]; then
      continue;
    fi;
    # A declaration has its type before the name, which ends with a word or a star. A call has
    # none, but for the one whose answer a function gives back.
    if [[ "${CODE_KINDS[index - 1]}" != 'word' && "${CODE_TEXTS[index - 1]}" != '*' ]]; then
      continue;
    fi;
    if [ "${CODE_TEXTS[index - 1]}" = 'return' ]; then
      continue;
    fi;
    # The first parameter ends with two stars and its name.
    split_at "$((index + 2))" "${PARTNERS[index + 1]}" ',';
    end=${PART_ENDS[0]};
    if [[ "${CODE_TEXTS[end - 2]}" != '*' || "${CODE_TEXTS[end - 3]}" != '*' ]]; then
      report "${CODE_LINES[index]}" "${CODE_TEXTS[index]}() ends the life of an object: take the address of the caller's pointer first, as in \"void matrix_destroy(struct matrix **matrix)\", and set that pointer to NULL. Then a second call does nothing, and no variable keeps the address of memory that is gone.";
    fi;
  done;
}

# Function to find each extern in a source.
#
# Usage:
#   find_externs;
find_externs() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" = 'extern' ]; then
      report "${CODE_LINES[index]}" 'include the header that declares it, without an extern here.';
    fi;
  done;
}

# Function to find each #include that stands below code.
#
# Usage:
#   find_late_includes;
find_late_includes() {
  local index=0;
  if [ "$CODE_END" -eq "$CODE_START" ]; then
    return;
  fi;
  for index in "${!DIRECTIVE_TEXTS[@]}"; do
    if [[ "${DIRECTIVE_LINES[index]}" -gt "${CODE_LINES[CODE_START]}" && "${DIRECTIVE_TEXTS[index]}" =~ $INCLUDE_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'put the #include above the code.';
    fi;
  done;
}

# Function to find the macros that a function or plain C11 makes needless.
#
# Usage:
#   find_directives;
find_directives() {
  local index=0;
  local text='';
  for index in "${!DIRECTIVE_TEXTS[@]}"; do
    text=${DIRECTIVE_TEXTS[index]};
    if [[ "$text" =~ $MACRO_WITH_PARAMETERS_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'write a static function, not a macro with parameters.';
    fi;
    if [[ "$text" =~ $SYSTEM_MACRO_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'leave this macro out: the code is plain C11.';
    fi;
  done;
}

# Function to find each goto.
#
# Usage:
#   find_gotos;
find_gotos() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" = 'goto' ]; then
      report "${CODE_LINES[index]}" 'leave goto out: use a function and return.';
    fi;
  done;
}

# Function to find the library's messages on stderr that don't start with
# "Error: ". Tests and examples may write what they want.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_messages src/csv.c;
find_messages() {
  local file=$1;
  local index=0;
  local message='';
  if [[ ! "$file" =~ $LIBRARY_PATH_PATTERN ]]; then
    return;
  fi;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" != 'fprintf' || "${CODE_TEXTS[*]:index + 1:3}" != '( stderr ,' ]]; then
      continue;
    fi;
    # A message made of parts starts with %s, and a list's rows with spaces.
    message=${CODE_TEXTS[index + 4]};
    if [[ "$message" == '"'* && "$message" != '"Error: '* && "$message" != '"%s'* && "$message" != '"  '* ]]; then
      report "${CODE_LINES[index]}" 'start the message with "Error: ".';
    fi;
  done;
}

# Function to check the code in FILE_LINES, and to print its problems.
#
# Usage:
#   check_code;
check_code() {
  find_code;
  if [ "$UNPAIRED_LINE" -gt 0 ]; then
    print_problems "$FILE";
    return;
  fi;
  find_messages "$FILE";
  find_split_lines;
  find_shared_lines;
  find_steps;
  find_assignments_in_conditions;
  find_calls;
  find_long_functions "$FILE";
  find_crowded_statements;
  find_directives;
  find_gotos;
  find_changed_parameters;
  find_changed_counters;
  find_static_variables "$FILE";
  find_needless_consts;
  find_late_includes;
  find_prototypes;
  find_changing_questions "$FILE";
  find_statuses "$FILE";
  find_destroy_functions "$FILE";
  if [[ "$FILE" == *.h ]]; then
    find_header_code;
  else
    find_externs;
  fi;
  print_problems "$FILE";
}

# Function to check one file, and to print its problems.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  FILE=$1;
  read_file_lines "$FILE" || return 1;
  check_each_block "$FILE" check_code;
}

check_side_by_side check_file "$@";
print_results;
