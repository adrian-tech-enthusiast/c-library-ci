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

# @file headers.sh
# @brief Lists what the headers of include/ leave out for somebody who writes a program with them.
#
# The context of a callback is its last parameter. A program that writes many of them then finds it
# at the same place in each one.
#
# The main header says what two threads may do at the same time. Nobody can see that in the code,
# and a program that guesses wrong fails only now and then. The main header is the one with the
# name of the library. A library without one says it in the first comment of any header. One word,
# thread or threads, is enough: what it says is for a reader to check.
#
# The README names each function in full, so a search for it finds it. A name that stands for
# several, such as "the same with the suffix f", finds none of them. Steps that no program calls may
# stand together under the start that their names share, such as `word_reader_`. The word that every
# name of the library starts with is no such group. A name with _internal_ in it is no promise.
#
# The script prints each place, and ends with 1 when there is one.
#
# @usage
#   headers.sh README.md include/*.h
#
# Arguments:
#   $1    - The README. When there is none, no function is looked for in it.
#   $2... - The headers.
#
# Environment:
#   LIBRARY_NAME           - The library, such as libword.
#   FUNCTION_PREFIXES      - What its names start with, such as "word" or "vector matrix".
#   HEADER_WITHOUT_THREADS - Why the main header says nothing about threads; empty when it does.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

LIBRARY_NAME=${LIBRARY_NAME:-};
FUNCTION_PREFIXES=${FUNCTION_PREFIXES:-};
HEADER_WITHOUT_THREADS=${HEADER_WITHOUT_THREADS:-};
THREAD_PATTERN='(^|[^A-Za-z0-9_])[Tt]hreads?([^A-Za-z0-9_]|$)';
# The type of a context, in front of its name: void *, const void * and void *const.
CONTEXT_PATTERN='(^| )void \*( const)?$';

declare -A IS_NAMED=();   # 1 for each word of the README.
GROUPS_OF_NAMES=();       # What the README names by its start, such as word_reader_.

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/code.sh" || exit 1;

# Function to keep each word of the README, and the groups that it names.
#
# Usage:
#   read_readme;
read_readme() {
  local word='';
  while IFS= read -r word; do
    IS_NAMED[$word]=1;
  done < <(grep -oE '[A-Za-z_][A-Za-z0-9_]*' "$README" | sort -u);
  while IFS= read -r word; do
    word=${word//\`/};
    if [[ " $FUNCTION_PREFIXES " != *" ${word%_} "* ]]; then
      GROUPS_OF_NAMES+=("$word");
    fi;
  done < <(grep -oE '`[a-z][a-z0-9_]*_`' "$README" | sort -u);
}

# Function to read the comment with @file into FILE_COMMENT, and its first line into
# FILE_COMMENT_LINE. Without one they are empty and 1, and style.sh asks for it.
#
# Arguments:
#   $1 - The header.
#
# Usage:
#   read_file_comment include/word.h;
read_file_comment() {
  local file=$1;
  local number=0;
  local line='';
  local comment='';
  local start=0;
  FILE_COMMENT='';
  FILE_COMMENT_LINE=1;
  read_plain_lines "$file";
  for number in "${!FILE_LINES[@]}"; do
    line=${FILE_LINES[number]};
    if [[ "$line" == *'/*'* ]]; then
      comment='';
      start=$((number + 1));
    fi;
    comment+="$line"$'\n';
    if [[ "$line" == *'*/'* && "$comment" == *'@file'* ]]; then
      FILE_COMMENT=$comment;
      FILE_COMMENT_LINE=$start;
      return;
    fi;
  done;
}

# Function to check that the main header says something about threads, or that library.conf says why
# it doesn't.
#
# Arguments:
#   $@ - The headers.
#
# Usage:
#   check_threads include/word.h include/word_reader.h;
check_threads() {
  local header='';
  local name='';
  local place='';
  local main_headers=();

  # The library and its header can have their _ at other places: libstatemachine has state_machine.h.
  for header in "$@"; do
    name=${header##*/};
    name=${name%.h};
    if [ "lib${name//_/}" = "${LIBRARY_NAME//_/}" ]; then
      main_headers+=("$header");
    fi;
  done;
  if [ "${#main_headers[@]}" -eq 0 ]; then
    main_headers=("$@");
  fi;
  for header in "${main_headers[@]}"; do
    read_file_comment "$header";
    place=${place:-$header:$FILE_COMMENT_LINE};
    if [[ "$FILE_COMMENT" =~ $THREAD_PATTERN ]]; then
      if [ -n "$HEADER_WITHOUT_THREADS" ]; then
        echo "library.conf: remove HEADER_WITHOUT_THREADS: $header says something about threads.";
      fi;
      return;
    fi;
  done;
  if [[ -n "$place" && -z "$HEADER_WITHOUT_THREADS" ]]; then
    echo "$place: say in this comment what two threads may do at the same time, such as \"Several threads can call every function at the same time.\": nobody can see it in the code.";
  fi;
}

# Function to report a callback whose context isn't the last parameter: a type with a name, a field
# of a struct, or a parameter.
#
# Arguments:
#   $1 - The index of the ( before the * of the pointer to a function.
#
# Usage:
#   check_callback 17;
check_callback() {
  local open=$1;
  local parameters=$((PARTNERS[open] + 1));
  local name=${CODE_TEXTS[PARTNERS[open] - 1]};
  local part=0;
  local start=0;
  local type='';
  if [ "$name" = '*' ]; then
    name='this pointer to a function';
  fi;
  split_at "$((parameters + 1))" "${PARTNERS[parameters]}" ',';
  for part in "${!PART_STARTS[@]}"; do
    start=${PART_STARTS[part]};
    read_parameter "$start" "${PART_ENDS[part]}";
    if [[ "$PARAMETER_NAME" != 'context' || "$part" -eq "$((${#PART_STARTS[@]} - 1))" ]]; then
      continue;
    fi;
    type=${CODE_TEXTS[*]:start:PARAMETER_INDEX - start};
    if [[ "$type" =~ $CONTEXT_PATTERN ]]; then
      report "${CODE_LINES[PARAMETER_INDEX]}" "write context as the last parameter of $name: it stands there in every callback.";
    fi;
  done;
}

# Function to report the function that a statement declares, when the README doesn't name it. Its
# name stands before the last parenthesis outside the others: one before it belongs to an attribute.
#
# Arguments:
#   $1 - The index of the statement's first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   check_function 12 20;
check_function() {
  local start=$1;
  local end=$2;
  local index=0;
  local name_index=0;
  local name='';
  local group='';
  if [[ "${CODE_TEXTS[start]}" == 'typedef' || "${CODE_TEXTS[start]}" == '_Static_assert' ]]; then
    return;
  fi;
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '=') break ;;   # What follows is the value of a variable.
      '(')
        name_index=$((index - 1));
        index=${PARTNERS[index]};
        ;;
      '[') index=${PARTNERS[index]} ;;
    esac;
  done;
  name=${CODE_TEXTS[name_index]};

  # Without a name, it is a type, a variable, or a pointer to a function.
  if [[ "${CODE_KINDS[name_index]}" != 'word' || "$name" == *_internal_* || -n "${IS_NAMED[$name]:-}" ]]; then
    return;
  fi;
  for group in "${GROUPS_OF_NAMES[@]}"; do
    if [[ "$name" == "$group"* ]]; then
      return;
    fi;
  done;
  report "${CODE_LINES[name_index]}" "name $name() in $README, in full: nobody who searches there finds it.";
}

# Function to check one header.
#
# Arguments:
#   $1 - The header.
#
# Usage:
#   check_header include/word.h;
check_header() {
  local file=$1;
  local index=0;
  local number=0;
  local start=0;
  local end=0;
  local block_end=0;
  read_code "$file" || return 1;

  # statements.sh names a bracket without its partner.
  if [ "$UNPAIRED_LINE" -gt 0 ]; then
    return;
  fi;

  # A ( before a * starts a pointer to a function. What else starts so, such as (*value), has no
  # parameter with the name context.
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" == '(' && "${CODE_TEXTS[index + 1]}" == '*' ]]; then
      check_callback "$index";
    fi;
  done;
  if [ -f "$README" ]; then
    for number in "${!STATEMENT_STARTS[@]}"; do
      start=${STATEMENT_STARTS[number]};
      end=${STATEMENT_ENDS[number]};

      # What stands in a struct or in the body of a function declares none.
      if [ "$start" -lt "$block_end" ]; then
        continue;
      fi;
      check_function "$start" "$end";
      if [ "${CODE_TEXTS[end]}" = '{' ]; then
        block_end=${PARTNERS[end]};
      fi;
    done;
  fi;
  print_problems "$file";
}

README=$1;
shift;
if [ -f "$README" ]; then
  read_readme;
fi;
exit_code=0;
thread_problem=$(check_threads "$@");
if [ -n "$thread_problem" ]; then
  echo "$thread_problem";
  exit_code=1;
fi;
check_side_by_side check_header "$@";
print_results || exit_code=1;
exit "$exit_code";
