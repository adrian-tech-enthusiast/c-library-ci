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

# @file reasons.sh
# @brief Lists each place where an example of the README ends with a failure and says no reason.
#
# Who copies an example gets its ways out too. When one of them prints nothing, the program ends
# without a word, and its user has to guess. The job runs each example, but only the good way.
#
# The script reads each C block with a main(). A way out is a return of main() with a failure, a
# variable that main() returns and that gets one, and an exit(). A failure is EXIT_FAILURE, another
# constant that ends with _FAILURE, or a number that isn't 0. Three things count as the reason:
# - The block of the way out prints something.
# - The answer that decides was looked at before, in an if or an else for its bad values, and
#   something was printed there. A print outside of an if counts when it names the variable.
# - The answer comes from a function of the example that writes to stderr itself, or from a test
#   function, unit_test_...(), which prints its failures.
#
# A function of the example that hands its status to the caller ends nothing, so main() has to say
# the reason. The script can't see whether the printed sentence is the right one, and whether a
# function that writes to stderr does it for each of its failures. A variable that begins with a
# failure, and gets the success later, isn't looked at either.
#
# It prints each place, and ends with 1 when there is one.
#
# @usage
#   reasons.sh README.md include/*.h
#
# Arguments:
#   $1    - The README.
#   $2... - The headers of include/. The message names their function that gives a status its text.

# Each byte is a character.
export LC_ALL=C;

# What ends a program with a failure.
FAILURE_PATTERN='^([A-Z][A-Z0-9_]*_FAILURE|0*[1-9][0-9]*)$';
SUCCESS_PATTERN='^([A-Z][A-Z0-9_]*_SUCCESS|0+)$';
# What prints for a person: the functions of C, and those of a library whose name says so. A "log" in
# a name can be a logarithm, so the functions of the logger stand below.
PRINTER_PATTERN='^(v?f?w?printf|f?puts|f?putc|putchar|perror|fwrite|[a-z0-9_]+_print(_[a-z0-9_]+)?)$';
# What says a reason wherever it is called, because it goes to stderr or to a log.
REASON_PATTERN='^(perror|logger_(log|log_text|error|warning|critical)|unit_test_[a-z0-9_]+)$';
# A word that stands for a value that never changes.
CONSTANT_PATTERN='^([A-Z][A-Z0-9_]*|true|false)$';
TYPE_PATTERN='^(sizeof|[a-z0-9_]+_t)$';
ASSIGNMENT_PATTERN='^([-+*/|&]?=)$';
COMPARISON_PATTERN='^(==|!=|<|>|<=|>=)$';
TEXT_FUNCTION_PATTERN='([a-z0-9_]+_status_text)\(';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/code.sh" || exit 1;

# Function to tell whether a function is called at a token.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   if is_call 12; then ...
is_call() {
  local index=$1;
  [[ "${CODE_KINDS[index]}" == 'word' && "${CODE_TEXTS[index + 1]}" == '(' && ! "${CODE_TEXTS[index]}" =~ $TYPE_PATTERN ]];
}

# Function to tell whether the call at a token says a reason by itself: it writes to stderr, or it
# is a function of the example that does.
#
# Arguments:
#   $1 - The index of the function's name.
#
# Usage:
#   if says_reason 12; then ...
says_reason() {
  local index=$1;
  local name=${CODE_TEXTS[index]};
  local end=${PARTNERS[index + 1]};
  if [[ "$name" =~ $REASON_PATTERN || -n "${SAYS_REASON[$name]:-}" ]]; then
    return 0;
  fi;
  [[ "$name" =~ $PRINTER_PATTERN && " ${CODE_TEXTS[*]:index + 2:end - index - 2} " == *' stderr '* ]];
}

# Function to tell whether the call at a token prints something.
#
# Arguments:
#   $1 - The index of the function's name.
#
# Usage:
#   if prints 12; then ...
prints() {
  local index=$1;
  [[ "${CODE_TEXTS[index]}" =~ $PRINTER_PATTERN || -n "${PRINTS[${CODE_TEXTS[index]}]:-}" ]] || says_reason "$index";
}

# Function to tell whether something is printed between two tokens.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   if has_print 12 40; then ...
has_print() {
  local start=$1;
  local end=$2;
  local index=0;
  for ((index = start; index < end; index++)); do
    if is_call "$index" && prints "$index"; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to find the functions of the example that print something, and those that say a reason,
# also through one another: each one stands in front of its caller. It fills PRINTS and SAYS_REASON.
#
# Usage:
#   find_printing_functions;
find_printing_functions() {
  local number=0;
  local name='';
  local index=0;
  PRINTS=();
  SAYS_REASON=();
  for number in "${!FUNCTION_NAMES[@]}"; do
    name=${CODE_TEXTS[FUNCTION_NAMES[number]]};
    for ((index = FUNCTION_STARTS[number]; index < FUNCTION_ENDS[number]; index++)); do
      if is_call "$index" && says_reason "$index"; then
        SAYS_REASON[$name]=1;
      elif is_call "$index" && prints "$index"; then
        PRINTS[$name]=1;
      fi;
    done;
  done;
}

# Function to find what the last assignment before a token gives a variable. It sets VALUE_START and
# VALUE_END, which is the index after the value, or VALUE_START to 0 when there is none.
#
# Arguments:
#   $1 - The variable.
#   $2 - The index of the token.
#
# Usage:
#   find_value is_done 80;
find_value() {
  local name=$1;
  local index=$2;
  VALUE_START=0;
  VALUE_END=0;
  for ((index = index - 1; index > SCOPE_START; index--)); do
    if [[ "${CODE_TEXTS[index]}" == "$name" && "${CODE_TEXTS[index + 1]}" == '=' && "${CODE_TEXTS[index - 1]}" != '.' && "${CODE_TEXTS[index - 1]}" != '->' ]]; then
      VALUE_START=$((index + 2));
      find_value_end "$VALUE_START";
      return;
    fi;
  done;
}

# Function to find the end of a value: the comma or the semicolon behind it. It sets VALUE_END.
#
# Arguments:
#   $1 - The index of its first token.
#
# Usage:
#   find_value_end 14;
find_value_end() {
  local index=$1;
  while [[ "${CODE_TEXTS[index]}" != ';' && "${CODE_TEXTS[index]}" != ',' && "${CODE_TEXTS[index]}" != ')' ]]; do
    index=${PARTNERS[index]:-$index};
    index=$((index + 1));
  done;
  VALUE_END=$index;
}

# Function to read one comparison of a condition, such as "status == WORD_OK", or a value that
# stands alone. It adds to TESTS, VARIABLES and CALLS. A variable that only keeps a comparison
# stands for it.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index after the last one.
#   $3 - 1 when it is true for a success, and 0 when it is true for a failure.
#   $4 - The index of the token where the condition is asked.
#
# Usage:
#   read_test 12 15 1 80;
read_test() {
  local start=$1;
  local end=$2;
  local is_success=$3;
  local place=$4;
  local index=0;
  local text='';
  local test=" ${CODE_TEXTS[*]:start:end - start} ";
  if [[ "$end" -eq "$((start + 1))" && "${CODE_KINDS[start]}" == 'word' ]]; then
    find_value "${CODE_TEXTS[start]}" "$place";
    text=" ${CODE_TEXTS[*]:VALUE_START:VALUE_END - VALUE_START} ";
    if [[ "$VALUE_START" -gt 0 && "$text" =~ ' '(==|!=|<|>|<=|>=|!)' ' ]] && ! has_call "$VALUE_START" "$VALUE_END"; then
      read_condition "$VALUE_START" "$VALUE_END" "$is_success" "$VALUE_START";
      return;
    fi;
  fi;
  if [ "$is_success" -eq 0 ]; then
    case "$test" in
      *' == '*) test=${test/ == / != } ;;
      *' != '*) test=${test/ != / == } ;;
      *' > 0 '*) test=${test/ > 0 / == 0 } ;;
      *) test=" !$test" ;;
    esac;
  fi;
  TESTS+=("$test");
  for ((index = start; index < end; index++)); do
    text=${CODE_TEXTS[index]};
    if [[ "${CODE_KINDS[index]}" == 'word' && "${CODE_TEXTS[index + 1]}" == '(' ]]; then
      if is_call "$index"; then
        CALLS+=("$index");
      fi;
      index=${PARTNERS[index + 1]};
    elif [[ "${CODE_KINDS[index]}" == 'word' && "${CODE_TEXTS[index - 1]}" != '.' && "${CODE_TEXTS[index - 1]}" != '->' && ! "$text" =~ $CONSTANT_PATTERN && ! "$text" =~ $TYPE_PATTERN && -z "${IS_TYPE_WORD[$text]:-}" ]]; then
      VARIABLES+=("$text");
    fi;
  done;
}

# Function to tell whether a function is called between two tokens.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   if has_call 12 40; then ...
has_call() {
  local start=$1;
  local end=$2;
  local index=0;
  for ((index = start; index < end; index++)); do
    if is_call "$index"; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to read a condition into its comparisons. It adds to TESTS what is true for a success, to
# VARIABLES the variables, and to CALLS the indexes of the functions that are called.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index after the last one.
#   $3 - 1 when it is true for a success, and 0 when it is true for a failure.
#   $4 - The index of the token where it is asked.
#
# Usage:
#   read_condition 12 20 0 80;
read_condition() {
  local start=$1;
  local end=$2;
  local is_success=$3;
  local place=$4;
  local mark='';
  local number=0;
  local -a starts=();
  local -a ends=();
  while [[ "${CODE_TEXTS[start]}" == '(' && "${PARTNERS[start]}" -eq "$((end - 1))" ]]; do
    start=$((start + 1));
    end=$((end - 1));
  done;
  for mark in '||' '&&'; do
    split_at "$start" "$end" "$mark";
    if [ "${#PART_STARTS[@]}" -gt 1 ]; then
      starts=("${PART_STARTS[@]}");
      ends=("${PART_ENDS[@]}");
      for number in "${!starts[@]}"; do
        read_condition "${starts[number]}" "${ends[number]}" "$is_success" "$place";
      done;
      return;
    fi;
  done;
  if [ "${CODE_TEXTS[start]}" = '!' ]; then
    read_condition "$((start + 1))" "$end" "$((1 - is_success))" "$place";
    return;
  fi;
  read_test "$start" "$end" "$is_success" "$place";
}

# Function to read the condition of a block: of an if or a loop, or those of every if in front of an
# else. It fills TESTS, VARIABLES and CALLS as if the block were the good way, and sets BLOCK_WORD
# to if, else, while, for or switch, or to nothing for a block without a condition.
#
# Arguments:
#   $1 - The index of the block's {.
#
# Usage:
#   read_block 40;
read_block() {
  local brace=$1;
  local open=0;
  TESTS=();
  VARIABLES=();
  CALLS=();
  BLOCK_WORD='';
  if [ "${CODE_TEXTS[brace - 1]}" = ')' ]; then
    open=${PARTNERS[brace - 1]};
    BLOCK_WORD=${CODE_TEXTS[open - 1]};
    if [[ "$BLOCK_WORD" == 'for' ]]; then
      split_at "$((open + 1))" "$((brace - 1))" ';';
      if [ "${PART_STARTS[1]}" -lt "${PART_ENDS[1]}" ]; then
        read_condition "${PART_STARTS[1]}" "${PART_ENDS[1]}" 1 "$brace";
      fi;
      return;
    fi;
    read_condition "$((open + 1))" "$((brace - 1))" 1 "$brace";
    return;
  fi;
  if [ "${CODE_TEXTS[brace - 1]}" != 'else' ]; then
    return;
  fi;
  BLOCK_WORD='else';
  # Each if of the chain: its block stands before the "else", and its condition before that.
  while [[ "${CODE_TEXTS[brace - 1]}" == 'else' && "${CODE_TEXTS[brace - 2]}" == '}' ]]; do
    brace=${PARTNERS[brace - 2]};
    open=${PARTNERS[brace - 1]};
    read_condition "$((open + 1))" "$((brace - 1))" 1 "$brace";
    brace=$((open - 1));
  done;
}

# Function to find the block around a token. It sets BLOCK_START to the index of its {.
#
# Arguments:
#   $1 - The index of the token, or that of a { whose outer block is wanted.
#
# Usage:
#   find_block 42;
find_block() {
  local token=$1;
  local index=0;
  for ((index = token - 1; index > SCOPE_START; index--)); do
    if [[ "${CODE_TEXTS[index]}" == '{' && "${PARTNERS[index]}" -gt "$token" ]]; then
      break;
    fi;
  done;
  BLOCK_START=$index;
}

# Function to tell whether a block runs for a bad value of a variable, and not for a good one. A loop
# runs on, so it tells nothing about the end.
#
# Arguments:
#   $1 - The index of the block's {.
#   $2 - The variable.
#
# GOOD_TESTS has the comparisons that are true for a success.
#
# Usage:
#   if is_bad_block 40 status; then ...
is_bad_block() {
  local brace=$1;
  local variable=$2;
  local good_test='';
  local is_good=0;
  read_block "$brace";
  if [[ " ${VARIABLES[*]} " != *" $variable "* || ! "$BLOCK_WORD" =~ ^(if|else|switch)$ ]]; then
    return 1;
  fi;
  for good_test in "${GOOD_TESTS[@]}"; do
    if [[ "|$(printf '%s|' "${TESTS[@]}")" == *"|$good_test|"* ]]; then
      is_good=1;
    fi;
  done;
  # An else is the other way round.
  if [ "$BLOCK_WORD" = 'else' ]; then
    return "$((1 - is_good))";
  fi;
  return "$is_good";
}

# Function to tell whether a print says the reason for a bad value of a variable: a block around it
# runs for such a value, or nothing decides about it and it names the variable.
#
# Arguments:
#   $1 - The index of the print.
#   $2 - The variable.
#   $3 - The index of the way out. A block around both of them decides nothing.
#
# Usage:
#   if is_about 52 status 80; then ...
is_about() {
  local print=$1;
  local variable=$2;
  local way=$3;
  local index=$print;
  local has_condition=0;
  local end=${PARTNERS[print + 1]};
  while true; do
    find_block "$index";
    index=$BLOCK_START;
    if [[ "$index" -le "$SCOPE_START" || "${PARTNERS[index]}" -gt "$way" ]]; then
      break;
    fi;
    has_condition=1;
    if is_bad_block "$index" "$variable"; then
      return 0;
    fi;
  done;
  [[ "$has_condition" -eq 0 && " ${CODE_TEXTS[*]:print + 2:end - print - 2} " == *" $variable "* ]];
}

# Function to tell whether a token stands in a block that asks about a variable.
#
# Arguments:
#   $1 - The index of the token.
#   $2 - The variable.
#   $3 - The index of the way out. A block around both of them doesn't count.
#
# Usage:
#   if is_asked_about 52 status 80; then ...
is_asked_about() {
  local index=$1;
  local variable=$2;
  local way=$3;
  while true; do
    find_block "$index";
    index=$BLOCK_START;
    if [[ "$index" -le "$SCOPE_START" || "${PARTNERS[index]}" -gt "$way" ]]; then
      return 1;
    fi;
    read_block "$index";
    if [[ " ${VARIABLES[*]} " == *" $variable "* ]]; then
      return 0;
    fi;
  done;
}

# Function to look who gives a variable its new value. It sets SOURCE to "reason" when every function
# that is called says a reason itself, to "silent" when one doesn't, and to "none" without a call.
#
# Arguments:
#   $1 - The index of the value's first token.
#   $2 - The index after the last one.
#
# Usage:
#   find_source 14 20;
find_source() {
  local start=$1;
  local end=$2;
  local index=0;
  SOURCE='none';
  for ((index = start; index < end; index++)); do
    if ! is_call "$index"; then
      continue;
    fi;
    if ! says_reason "$index"; then
      SOURCE='silent';
      return;
    fi;
    SOURCE='reason';
    index=${PARTNERS[index + 1]};
  done;
}

# Function to tell whether the reason for a bad value of a variable is said before a way out.
#
# It goes through the function up to there. Each call that gives the variable a value and prints no
# reason leaves one to say, and a print about the variable says it.
#
# Arguments:
#   $1 - The variable.
#   $2 - The index of the token where it is asked. What it gets behind that changes nothing.
#   $3 - The index of the way out.
#
# Usage:
#   if is_said status 76 80; then ...
is_said() {
  local variable=$1;
  local question=$2;
  local way=$3;
  local index=0;
  local before='';
  local after='';
  local state='unknown';
  for ((index = SCOPE_START; index < way; index++)); do
    if is_call "$index" && prints "$index" && is_about "$index" "$variable" "$way"; then
      state='said';
      continue;
    fi;
    before=${CODE_TEXTS[index - 1]};
    after=${CODE_TEXTS[index + 1]};
    if [[ "$index" -ge "$question" || "${CODE_TEXTS[index]}" != "$variable" || "$before" == '.' || "$before" == '->' ]]; then
      continue;
    fi;
    if [[ "$after" == '++' || "$before" == '++' ]]; then
      # A count of mistakes: the block that counts one has to print it.
      find_block "$index";
      state='open';
      if has_print "$BLOCK_START" "${PARTNERS[BLOCK_START]}"; then
        state='said';
      fi;
    elif [[ "$after" =~ $ASSIGNMENT_PATTERN ]]; then
      find_value_end "$((index + 2))";
      find_source "$((index + 2))" "$VALUE_END";
      if [ "$SOURCE" = 'silent' ]; then
        state='open';
      elif [[ "$state" == 'unknown' ]] || { [ "$SOURCE" = 'reason' ] && ! is_asked_about "$index" "$variable" "$way"; }; then
        # A value that no call gives is no failure yet. A call in a block that asks about the
        # variable comes only after a good value, so a bad one is still to say.
        state='said';
      fi;
    elif [[ "$before" == '&' && ( "${CODE_TEXTS[index - 2]}" == '(' || "${CODE_TEXTS[index - 2]}" == ',' ) ]]; then
      # A call writes to it.
      state='open';
    fi;
  done;
  [ "$state" = 'said' ];
}

# Function to tell whether the reason is said for a condition that decides about a failure.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index after the last one.
#   $3 - 1 when it is true for a success, and 0 when it is true for a failure.
#   $4 - The index of the way out.
#
# Usage:
#   if is_condition_said 12 15 1 80; then ...
is_condition_said() {
  local start=$1;
  local end=$2;
  local is_success=$3;
  local way=$4;
  TESTS=();
  VARIABLES=();
  CALLS=();
  read_condition "$start" "$end" "$is_success" "$start";
  are_answers_said "$start" "$way";
}

# Function to tell whether the reason is said for each variable and each call in VARIABLES and CALLS.
#
# Arguments:
#   $1 - The index of the token where they are asked.
#   $2 - The index of the way out.
#
# Usage:
#   if are_answers_said 76 80; then ...
are_answers_said() {
  local question=$1;
  local way=$2;
  local index=0;
  local variable='';
  local variables=("${VARIABLES[@]}");
  local calls=("${CALLS[@]}");
  GOOD_TESTS=("${TESTS[@]}");
  if [ "$((${#variables[@]} + ${#calls[@]}))" -eq 0 ]; then
    return 1;
  fi;
  for index in "${calls[@]}"; do
    if ! says_reason "$index"; then
      return 1;
    fi;
  done;
  for variable in "${variables[@]}"; do
    if ! is_said "$variable" "$question" "$way"; then
      return 1;
    fi;
  done;
}

# Function to tell whether the reason is said for a way out that is always a failure. Its block
# prints something, or the condition of the block is about an answer whose reason is said.
#
# Arguments:
#   $1 - The index of the way out.
#
# Usage:
#   if is_block_said 80; then ...
is_block_said() {
  local way=$1;
  local brace=0;
  local index=0;
  local start=0;
  find_block "$way";
  brace=$BLOCK_START;
  if [ "$brace" -le "$SCOPE_START" ]; then
    # The body of the function: what stands behind its last block.
    start=$SCOPE_START;
    for ((index = SCOPE_START + 1; index < way; index++)); do
      if [[ "${CODE_TEXTS[index]}" == '{' && "${IS_LIST[index]}" -eq 0 ]]; then
        index=${PARTNERS[index]};
        start=$index;
      fi;
    done;
    has_print "$start" "$way";
    return;
  fi;
  if has_print "$brace" "${PARTNERS[brace]}"; then
    return 0;
  fi;
  read_block "$brace";
  case "$BLOCK_WORD" in
    'if') is_condition_said "$((PARTNERS[brace - 1] + 1))" "$((brace - 1))" 0 "$way" ;;
    'else') are_answers_said "$brace" "$way" ;;
    *) return 1 ;;
  esac;
}

# Function to report a way out.
#
# Arguments:
#   $1 - The index of the statement's first token.
#
# Usage:
#   report_way 78;
report_way() {
  local line=${CODE_LINES[$1]};
  local statement=${FILE_LINES[line - 1]};
  statement=${statement#"${statement%%[![:blank:]]*}"};
  report "$line" "print the reason before \"$statement\": the program ends with a failure here, and nothing says why$ADVICE.";
}

# Function to check a value that ends the program.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index after the last one.
#   $3 - The index of the statement's first token, for the report.
#   $4 - The index of the way out.
#
# Usage:
#   check_value 79 82 78 78;
check_value() {
  local start=$1;
  local end=$2;
  local statement=$3;
  local way=$4;
  local first='';
  local second='';
  local middle=0;
  local is_success=1;
  while [[ "${CODE_TEXTS[start]}" == '(' && "${PARTNERS[start]}" -eq "$((end - 1))" ]]; do
    start=$((start + 1));
    end=$((end - 1));
  done;
  if [[ "${CODE_TEXTS[*]:start:end - start}" =~ $FAILURE_PATTERN || "${CODE_TEXTS[start]}" == '-' ]]; then
    is_block_said "$statement" || report_way "$statement";
    return;
  fi;

  # The choice between a success and a failure.
  split_at "$start" "$end" '?';
  if [ "${#PART_STARTS[@]}" -eq 2 ]; then
    middle=${PART_ENDS[0]};
    split_at "$((middle + 1))" "$end" ':';
    first=${CODE_TEXTS[*]:PART_STARTS[0]:PART_ENDS[0] - PART_STARTS[0]};
    second=${CODE_TEXTS[*]:PART_STARTS[1]:PART_ENDS[1] - PART_STARTS[1]};
    if [[ "$first" =~ $FAILURE_PATTERN && "$second" =~ $SUCCESS_PATTERN ]]; then
      is_success=0;
    elif [[ ! "$first" =~ $SUCCESS_PATTERN || ! "$second" =~ $FAILURE_PATTERN ]]; then
      return;
    fi;
    is_condition_said "$start" "$middle" "$is_success" "$way" || report_way "$statement";
    return;
  fi;

  # What another function of the example gives back.
  if is_call "$start" && [ "${PARTNERS[start + 1]}" -eq "$((end - 1))" ]; then
    if [[ -n "${IS_OWN_FUNCTION[${CODE_TEXTS[start]}]:-}" ]] && ! says_reason "$start"; then
      report_way "$statement";
    fi;
    return;
  fi;

  # A comparison is 1, a failure, when it is true.
  if [[ " ${CODE_TEXTS[*]:start:end - start} " =~ ' '(==|!=|<|>|<=|>=|!)' ' ]]; then
    is_condition_said "$start" "$end" 0 "$way" || report_way "$statement";
  fi;
}

# Function to check the ways out of a function: the returns of main(), the variable that it returns,
# and each exit().
#
# Arguments:
#   $1 - The function's place in FUNCTION_NAMES.
#
# Usage:
#   check_function 2;
check_function() {
  local number=$1;
  local name=${CODE_TEXTS[FUNCTION_NAMES[number]]};
  local index=0;
  local start=0;
  local end=0;
  local variable='';
  local way=0;
  SCOPE_START=${FUNCTION_STARTS[number]};
  for index in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[index]};
    end=${STATEMENT_ENDS[index]};
    if [[ "$start" -le "$SCOPE_START" || "$end" -gt "${FUNCTION_ENDS[number]}" ]]; then
      continue;
    fi;
    if [[ "${CODE_TEXTS[start]}" == 'exit' ]]; then
      check_value "$((start + 2))" "$((end - 1))" "$start" "$start";
    elif [[ "$name" == 'main' && "${CODE_TEXTS[start]}" == 'return' ]]; then
      check_value "$((start + 1))" "$end" "$start" "$start";
      if [[ "$end" -eq "$((start + 2))" && "${CODE_KINDS[start + 1]}" == 'word' ]]; then
        variable=${CODE_TEXTS[start + 1]};
        way=$start;
      fi;
    fi;
  done;
  if [ -n "$variable" ]; then
    check_variable "$variable" "$way";
  fi;
}

# Function to check the values that the variable gets which main() returns.
#
# Arguments:
#   $1 - The variable.
#   $2 - The index of the return.
#
# Usage:
#   check_variable exit_status 120;
check_variable() {
  local variable=$1;
  local way=$2;
  local index=0;
  local statement=0;
  for ((index = SCOPE_START; index < way; index++)); do
    if [[ "${CODE_TEXTS[index]}" != "$variable" || "${CODE_TEXTS[index + 1]}" != '=' ]]; then
      continue;
    fi;
    find_value_end "$((index + 2))";
    statement=$index;
    find_block "$index";
    # A failure as the first value is no way out yet: a later one can be the success.
    if [[ "$BLOCK_START" -le "$SCOPE_START" && "${CODE_TEXTS[index + 2]}" =~ $FAILURE_PATTERN && "${CODE_TEXTS[index + 3]}" == ';' ]]; then
      continue;
    fi;
    check_value "$((index + 2))" "$VALUE_END" "$statement" "$way";
  done;
}

# Function to check the code in FILE_LINES, and to print its problems. A block without a main() is no
# program, and ends nothing.
#
# Usage:
#   check_code;
check_code() {
  local number=0;
  local has_main=0;
  find_code;
  IS_OWN_FUNCTION=();
  for number in "${!FUNCTION_NAMES[@]}"; do
    IS_OWN_FUNCTION[${CODE_TEXTS[FUNCTION_NAMES[number]]}]=1;
  done;
  has_main=${IS_OWN_FUNCTION[main]:-0};
  # statements.sh reports a bracket without its partner.
  if [[ "$UNPAIRED_LINE" -gt 0 || "$has_main" -eq 0 ]]; then
    return;
  fi;
  find_printing_functions;
  for number in "${!FUNCTION_NAMES[@]}"; do
    check_function "$number";
  done;
  if [ "${#PROBLEMS[@]}" -gt 0 ]; then
    STATUS=1;
  fi;
  print_problems "$README";
}

README=$1;
shift;
STATUS=0;
ADVICE='';
declare -A PRINTS=();
declare -A SAYS_REASON=();
declare -A IS_OWN_FUNCTION=();
GOOD_TESTS=();
if [ "$#" -gt 0 ]; then
  text_function=$(grep -ohE "$TEXT_FUNCTION_PATTERN" "$@" | sort -u | head -n 1);
  if [ -n "$text_function" ]; then
    ADVICE=". $text_function) gives a status its text";
  fi;
fi;
read_file_lines "$README" || exit 1;
check_each_block "$README" check_code;
exit "$STATUS";
