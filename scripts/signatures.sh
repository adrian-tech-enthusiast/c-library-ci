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

# @file signatures.sh
# @brief Lists the pointers to functions whose type stands in more than one place.
#
# Such a type is hard to read: int (*compare)(const void *first, const void *second).
# In one place it can stay. When it stands in a second one, a typedef gives it a name,
# and both places say the same word. The script compares all files with each other. It
# prints each place with its file and line, and ends with 1 when there is one.
#
# A function is one place, with its declaration and its definition. Each field of a
# struct and each variable is one too. Two types are the same when they differ only in
# the names of the parameters.
#
# @usage
#   signatures.sh include/*.h src/*.c tests/*.c

# Each byte is a character.
export LC_ALL=C;

# What stands before the name of a type, in place of an owner.
TYPE_MARK='typedef ';

# The words before a variable that say where it lives. They are no part of its type.
declare -A IS_STORAGE_WORD=([extern]=1 [static]=1 [register]=1 [_Thread_local]=1);

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/code.sh" || exit 1;

# Function to tell whether a ( starts the name of a pointer to a function, as in
# int (*compare)(int first, int second).
#
# Arguments:
#   $1 - The index of the (.
#
# Usage:
#   if is_function_pointer 17; then
is_function_pointer() {
  local open=$1;
  [[ "${CODE_TEXTS[open + 1]}" == '*' && "${CODE_TEXTS[PARTNERS[open] + 1]:-}" == '(' ]];
}

# Function to write the type of a pointer to a function into TYPE, without the names.
#
# Arguments:
#   $1 - The index of the first token of its result.
#   $2 - The index of the ( before the *.
#
# Usage:
#   write_type 12 14;
write_type() {
  local start=$1;
  local open=$2;
  local parameters=$((PARTNERS[open] + 1));
  local index=0;
  local part=0;
  TYPE="${CODE_TEXTS[*]:start:open - start} (*)(";
  split_at "$((parameters + 1))" "${PARTNERS[parameters]}" ',';
  for part in "${!PART_STARTS[@]}"; do
    read_parameter "${PART_STARTS[part]}" "${PART_ENDS[part]}";
    for ((index = PART_STARTS[part]; index < PART_ENDS[part]; index++)); do
      if [ "$index" -ne "$PARAMETER_INDEX" ]; then
        TYPE+=" ${CODE_TEXTS[index]}";
      fi;
    done;
    TYPE+=',';
  done;
}

# Function to print a place for the script itself: the type, whose it is, and the
# file and line, with a tab between them. The parameters of the pointer can be
# pointers to functions too.
#
# Arguments:
#   $1 - The index of the first token of the pointer's result.
#   $2 - The index of the ( before the *.
#   $3 - Whose type it is, such as sort_values().
#
# Usage:
#   print_place 12 14 'sort_values()';
print_place() {
  local start=$1;
  local open=$2;
  local owner=$3;
  write_type "$start" "$open";
  printf '%s\t%s\t%s\n' "$TYPE" "$owner" "$FILE:${CODE_LINES[open]}";
  print_parameters "$((PARTNERS[open] + 1))" "${owner/#"$TYPE_MARK"/the type }";
}

# Function to print the pointers to functions among some parameters.
#
# Arguments:
#   $1 - The index of the ( before the parameters.
#   $2 - Whose parameters they are.
#
# Usage:
#   print_parameters 17 'sort_values()';
print_parameters() {
  local open=$1;
  local owner=$2;
  local part=0;
  local index=0;
  local starts=();
  local ends=();
  split_at "$((open + 1))" "${PARTNERS[open]}" ',';
  starts=("${PART_STARTS[@]}");
  ends=("${PART_ENDS[@]}");
  for part in "${!starts[@]}"; do
    for ((index = starts[part]; index < ends[part]; index++)); do
      if [ "${CODE_TEXTS[index]}" != '(' ]; then
        continue;
      fi;
      if is_function_pointer "$index"; then
        print_place "${starts[part]}" "$index" "$owner";
      fi;
      break;
    done;
  done;
}

# Function to tell whether tokens are a type, and not the start of an expression such
# as "return (*order)(first, second)".
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   if is_type 12 14; then
is_type() {
  local start=$1;
  local end=$2;
  local index=0;
  case "${CODE_TEXTS[start]}" in
    'return' | 'else' | 'case') return 1 ;;
  esac;
  for ((index = start; index < end; index++)); do
    if [[ "${CODE_KINDS[index]}" != 'word' && "${CODE_TEXTS[index]}" != '*' ]]; then
      return 1;
    fi;
  done;
  [ "$end" -gt "$start" ];
}

# Function to print the places of a statement: the parameters of a function, or a
# pointer to one, which is a type, a field or a variable.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   print_statement 12 20;
print_statement() {
  local start=$1;
  local end=$2;
  local open=0;
  local name='';
  while [ -n "${IS_STORAGE_WORD[${CODE_TEXTS[start]}]:-}" ]; do
    start=$((start + 1));
  done;
  open=$start;
  while [[ "$open" -lt "$end" && "${CODE_TEXTS[open]}" != '(' ]]; do
    open=$((open + 1));
  done;
  if [ "$open" -eq "$end" ] || ! is_type "$start" "$open"; then
    return;
  fi;
  name=${CODE_TEXTS[open - 1]};
  if ! is_function_pointer "$open"; then
    if [[ -z "$FUNCTION_NAME" && "${CODE_KINDS[open - 1]}" == 'word' ]]; then
      print_parameters "$open" "$name()";
    fi;
    return;
  fi;
  name=${CODE_TEXTS[open + 2]};
  if [ "$name" = 'const' ]; then
    name=${CODE_TEXTS[open + 3]};
  fi;
  if [ "${CODE_TEXTS[start]}" = 'typedef' ]; then
    print_place "$((start + 1))" "$open" "$TYPE_MARK$name";
  elif [ -n "$FUNCTION_NAME" ]; then
    print_place "$start" "$open" "the variable $name in $FUNCTION_NAME()";
  elif [ -n "$STRUCT_NAME" ]; then
    print_place "$start" "$open" "the field $name of struct $STRUCT_NAME";
  else
    print_place "$start" "$open" "the variable $name";
  fi;
}

# Function to print each place of a file where the type of a pointer to a function
# stands.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   print_places src/csv.c;
print_places() {
  local number=0;
  local start=0;
  local end=0;
  local function_number=0;
  local block_end=0;
  FILE=$1;
  FUNCTION_NAME='';
  STRUCT_NAME='';
  read_code "$FILE" || return 1;
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    end=${STATEMENT_ENDS[number]};
    if [ "$start" -gt "$block_end" ]; then
      FUNCTION_NAME='';
      STRUCT_NAME='';
    fi;
    print_statement "$start" "$end";
    if [[ -n "$FUNCTION_NAME" || "${CODE_TEXTS[end]}" != '{' ]]; then
      continue;
    fi;

    # What follows stands in the body of a function, or in a struct.
    block_end=${PARTNERS[end]};
    if [ "${FUNCTION_STARTS[function_number]:-0}" -eq "$end" ]; then
      FUNCTION_NAME=${CODE_TEXTS[FUNCTION_NAMES[function_number]]};
      function_number=$((function_number + 1));
    else
      STRUCT_NAME=${CODE_TEXTS[end - 1]};
    fi;
  done;
}

check_side_by_side print_places "$@";

# The name of a type, and who has it without a name: the first one and another one.
declare -A TYPE_NAMES=();
declare -A FIRST_OWNERS=();
declare -A OTHER_OWNERS=();
PLACES=$(print_results);
while IFS=$'\t' read -r type owner place; do
  if [ -z "$type" ]; then
    continue;
  fi;
  if [[ "$owner" == "$TYPE_MARK"* ]]; then
    TYPE_NAMES[$type]=${owner#"$TYPE_MARK"};
  elif [ "${FIRST_OWNERS[$type]:=$owner}" != "$owner" ]; then
    OTHER_OWNERS[$type]=${OTHER_OWNERS[$type]:-$owner};
  fi;
done <<< "$PLACES";

exit_code=0;
while IFS=$'\t' read -r type owner place; do
  if [[ -z "$type" || "$owner" == "$TYPE_MARK"* ]]; then
    continue;
  fi;
  if [ -n "${TYPE_NAMES[$type]:-}" ]; then
    echo "$place: $owner has a pointer to a function whose type has a name already: write ${TYPE_NAMES[$type]}.";
    exit_code=1;
  elif [ -n "${OTHER_OWNERS[$type]:-}" ]; then
    other_owner=${FIRST_OWNERS[$type]};
    if [ "$other_owner" = "$owner" ]; then
      other_owner=${OTHER_OWNERS[$type]};
    fi;
    echo "$place: $owner has the same pointer to a function as $other_owner: give its type a name that ends in _function.";
    exit_code=1;
  fi;
done <<< "$PLACES";
exit "$exit_code";
