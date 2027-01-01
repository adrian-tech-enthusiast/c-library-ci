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

# @file interface.sh
# @brief Compares what the headers of two versions of a library promise to a program.
#
# A program calls the functions of a library, fills its structs and writes its macros. The script
# reads each of them from the headers of both versions, and prints one line for each name that is
# gone, that has changed, or that is new:
#   gone: str_find()
#   changed: struct str_buffer: it was "char * text ; size_t size ;", and it is "char * text ;"
#   new: str_count_texts()
#
# A function is its result and the types of its parameters, a struct its fields in their order,
# and a value of an enum its number. Comments don't count, and neither do the names of parameters.
# A name with _internal_ in it is no promise.
#
# The list is no mistake by itself, so the script ends with 1 only when it can't read a header.
#
# What it can't tell: whether a function with the same types does something else.
#
# @usage
#   interface.sh <the include/ of the earlier version> <the include/ of this one>

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/code.sh" || exit 1;

# The words before a function or a variable that are no part of its type.
declare -A IS_STORAGE_WORD=([extern]=1 [static]=1 [inline]=1);
DEFINE_PATTERN='^#[[:space:]]*define[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)(.*)$';
# What a struct is as long as no header shows its fields.
HIDDEN='hidden fields';

# Function to keep what a name is in the list that PROMISES names. A struct that is declared once
# more without its fields keeps them.
#
# Arguments:
#   $1 - The name, such as "str_find()".
#   $2 - What it is.
#
# Usage:
#   keep 'struct str_buffer' 'char * text ;';
keep() {
  local name=$1;
  local text=$2;
  local -n promises=$PROMISES;
  if [[ "$name" == *_internal_* || ("$text" == "$HIDDEN" && -n "${promises[$name]:-}") ]]; then
    return;
  fi;
  promises[$name]=$text;
}

# Function to write the types of a list of parameters into TYPES, without their names.
#
# Arguments:
#   $1 - The index of the ( before them.
#
# Usage:
#   write_types 17;
write_types() {
  local open=$1;
  local part=0;
  local index=0;
  TYPES='';
  split_at "$((open + 1))" "${PARTNERS[open]}" ',';
  for part in "${!PART_STARTS[@]}"; do
    read_parameter "${PART_STARTS[part]}" "${PART_ENDS[part]}";
    TYPES+="${TYPES:+, }";
    for ((index = PART_STARTS[part]; index < PART_ENDS[part]; index++)); do
      if [ "$index" -ne "$PARAMETER_INDEX" ]; then
        TYPES+="${CODE_TEXTS[index]} ";
      fi;
    done;
    TYPES=${TYPES% };
  done;
}

# Function to keep each value of an enum. One without a number has the one after the value before
# it, so it changes with its place.
#
# Arguments:
#   $1 - The index of the { before the values.
#
# Usage:
#   keep_values 14;
keep_values() {
  local open=$1;
  local part=0;
  local start=0;
  local end=0;
  local earlier_value='the first value';
  split_at "$((open + 1))" "${PARTNERS[open]}" ',';
  for part in "${!PART_STARTS[@]}"; do
    start=${PART_STARTS[part]};
    end=${PART_ENDS[part]};

    # Behind the last comma stands nothing.
    if [ "$start" -eq "$end" ]; then
      continue;
    fi;
    if [ "$end" -gt "$((start + 1))" ]; then
      keep "${CODE_TEXTS[start]}" "${CODE_TEXTS[*]:start + 1:end - start - 1}";
    else
      keep "${CODE_TEXTS[start]}" "$earlier_value";
    fi;
    earlier_value="the value after ${CODE_TEXTS[start]}";
  done;
}

# Function to keep the function, the type or the variable of a statement.
#
# Arguments:
#   $1 - The index of its first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   keep_statement 12 20;
keep_statement() {
  local start=$1;
  local end=$2;
  local open=0;
  local name=0;
  local text='';
  if [ "${CODE_TEXTS[start]}" = '_Static_assert' ]; then
    return;
  fi;
  while [ -n "${IS_STORAGE_WORD[${CODE_TEXTS[start]}]:-}" ]; do
    start=$((start + 1));
  done;
  open=$start;
  while [[ "$open" -lt "$end" && "${CODE_TEXTS[open]}" != ['({['] ]]; do
    open=$((open + 1));
  done;
  case "${CODE_TEXTS[start]}:${CODE_TEXTS[end]}:$((end - start))" in
    struct:';':2 | union:';':2 | enum:';':2)
      keep "${CODE_TEXTS[start]} ${CODE_TEXTS[start + 1]}" "$HIDDEN";
      return;
      ;;
    struct:'{':2 | union:'{':2)
      keep "${CODE_TEXTS[start]} ${CODE_TEXTS[start + 1]}" "${CODE_TEXTS[*]:end + 1:PARTNERS[end] - end - 1}";
      return;
      ;;
  esac;
  if [[ "$open" -lt "$end" && "${CODE_TEXTS[open]}" == '{' ]]; then
    keep_values "$open";
    return;
  fi;
  name=$((open - 1));
  if [[ "$open" -lt "$end" && "${CODE_TEXTS[open]}" == '(' ]]; then
    if [ "${CODE_TEXTS[open + 1]}" != '*' ]; then
      write_types "$open";
      keep "${CODE_TEXTS[name]}()" "${CODE_TEXTS[*]:start:name - start} ($TYPES)";
      return;
    fi;

    # The type of a pointer to a function: typedef int (*name)(int first).
    name=$((open + 2));
    write_types "$((PARTNERS[open] + 1))";
    keep "${CODE_TEXTS[name]}" "${CODE_TEXTS[*]:start:open - start} (*) ($TYPES)";
    return;
  fi;

  # A variable, or a name for another type.
  text="${CODE_TEXTS[*]:start:name - start} ${CODE_TEXTS[*]:open:end - open}";
  keep "${CODE_TEXTS[name]}" "${text% }";
}

# Function to keep the macros of the header that was read. One without a value is the guard of its
# header.
#
# Usage:
#   keep_macros;
keep_macros() {
  local directive='';
  for directive in "${DIRECTIVE_TEXTS[@]}"; do
    if [[ "$directive" =~ $DEFINE_PATTERN && "${BASH_REMATCH[2]}" == *[![:space:]]* ]]; then
      keep "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]#"${BASH_REMATCH[2]%%[![:space:]]*}"}";
    fi;
  done;
}

# Function to read the headers of a folder into the list that PROMISES names.
#
# Arguments:
#   $1 - The folder.
#   $2 - The name of the list.
#
# Usage:
#   read_headers include NEW_PROMISES;
read_headers() {
  local folder=$1;
  local header='';
  local number=0;
  local start=0;
  local end=0;
  local block_end=0;
  PROMISES=$2;
  for header in "$folder"/*.h; do
    read_code "$header" || return 1;
    if [ "$UNPAIRED_LINE" -gt 0 ]; then
      echo "Error: $header:$UNPAIRED_LINE: a bracket has no partner, so the header can't be read." >&2;
      return 1;
    fi;
    keep_macros;
    block_end=0;
    for number in "${!STATEMENT_STARTS[@]}"; do
      start=${STATEMENT_STARTS[number]};
      end=${STATEMENT_ENDS[number]};

      # The fields of a struct are kept with it, and the body of a function is no promise.
      if [ "$start" -lt "$block_end" ]; then
        continue;
      fi;
      keep_statement "$start" "$end";
      if [ "${CODE_TEXTS[end]}" = '{' ]; then
        block_end=${PARTNERS[end]};
      fi;
    done;
  done;
}

declare -A OLD_PROMISES=();
declare -A NEW_PROMISES=();
read_headers "$1" OLD_PROMISES || exit 1;
read_headers "$2" NEW_PROMISES || exit 1;

{
  for name in "${!OLD_PROMISES[@]}"; do
    if [ -z "${NEW_PROMISES[$name]+known}" ]; then
      echo "gone: $name";
    elif [ "${NEW_PROMISES[$name]}" != "${OLD_PROMISES[$name]}" ]; then
      echo "changed: $name: it was \"${OLD_PROMISES[$name]}\", and it is \"${NEW_PROMISES[$name]}\"";
    fi;
  done;
  for name in "${!NEW_PROMISES[@]}"; do
    if [ -z "${OLD_PROMISES[$name]+known}" ]; then
      echo "new: $name";
    fi;
  done;
} | sort;
