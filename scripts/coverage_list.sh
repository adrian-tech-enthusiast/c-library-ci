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

# @file coverage_list.sh
# @brief Reads a library's list of the places that no test runs, .github/coverage.txt.
#
# Two scripts read the list, and they have to understand a line of it in the same way: coverage.sh
# compares it with what gcov counted, and entries.sh with the text of the code alone. Each one fills
# the arrays with the lines of code first.
#
# @usage
#   source coverage_list.sh;
#   read_list .github/coverage.txt;

LIST_NAME='.github/coverage.txt';   # The known places, from the library's folder.
LINE_FORM="<file> | <function> | <the line's text> | <the reason>";

# The lines of code, one after the other. The same index means the same line.
CODE_FILES=();
CODE_FUNCTIONS=();
CODE_TEXTS=();
declare -A FIRST_INDEXES;   # Where the lines of a file start in the arrays above.
declare -A END_INDEXES;     # Where they end: the index after the last one.

# The lines of the library's list.
LIST_LINES=();        # All of them, the comments too.
ENTRY_NUMBERS=();     # From here on only those that name a place. This is the line's number.
ENTRY_CONTENTS=();
ENTRY_FILES=();
ENTRY_FUNCTIONS=();
ENTRY_TEXTS=();
ENTRY_REASONS=();
ENTRY_STATES=();      # "gone" without such a line of code, "used" with a place that did not run, "left" otherwise.

# Function to take the spaces around a text away.
#
# Arguments:
#   $1 - The name of the variable with the text.
#
# Usage:
#   trim content;
trim() {
  local -n trimmed_text=$1;
  trimmed_text=${trimmed_text#"${trimmed_text%%[![:space:]]*}"};
  trimmed_text=${trimmed_text%"${trimmed_text##*[![:space:]]}"};
}

# Function to say whether a line of the list is a comment.
#
# Arguments:
#   $1 - The line.
#
# Usage:
#   if is_comment "$line"; then
is_comment() {
  local content=$1;
  trim content;
  [[ "$content" == '#'* ]];
}

# Function to find the text that a line of the list names, among the function's
# lines of code. A text can hold a | too, so the code says where it ends.
#
# Arguments:
#   $1 - The file that the line names.
#   $2 - The function that it names.
#   $3 - The rest of the line: the text, and the reason after a |.
#
# Outputs:
#   The text; nothing when the code has no such line.
#
# Usage:
#   text=$(find_text src/example.c example_add 'return 1; | no test yet');
find_text() {
  local name=$1;
  local function_name=$2;
  local rest=$3;
  local end_index=${END_INDEXES[$name]:-0};
  local index=${FIRST_INDEXES[$name]:-0};
  local text='';
  local longest_text='';
  for ((; index < end_index; index++)); do
    text=${CODE_TEXTS[index]};
    if [ "${CODE_FUNCTIONS[index]}" != "$function_name" ] || [ "${#text}" -le "${#longest_text}" ]; then
      continue;
    fi;
    if [[ "$rest" == "$text" || "$rest" == "$text |"* ]]; then
      longest_text=$text;
    fi;
  done;
  printf '%s' "$longest_text";
}

# Function to add a line of the list to the arrays above.
#
# Arguments:
#   $1 - The line's number.
#   $2 - The line, without the spaces around it.
#
# Usage:
#   add_entry 3 'src/example.c | example_add | return 1; | no test yet';
add_entry() {
  local number=$1;
  local content=$2;
  local name='';
  local function_name='';
  local rest='';
  local text='';
  local reason='';
  local state='gone';
  if [[ "$content" == *' | '*' | '* ]]; then
    name=${content%%' | '*};
    rest=${content#*' | '};
    function_name=${rest%%' | '*};
    rest=${rest#*' | '};
    text=$(find_text "$name" "$function_name" "$rest");
  fi;
  if [ -n "$text" ]; then
    state='left';
    reason=${rest#"$text"};
    reason=${reason#' |'};
    trim reason;
  fi;
  ENTRY_NUMBERS+=("$number");
  ENTRY_CONTENTS+=("$content");
  ENTRY_FILES+=("$name");
  ENTRY_FUNCTIONS+=("$function_name");
  ENTRY_TEXTS+=("$text");
  ENTRY_REASONS+=("$reason");
  ENTRY_STATES+=("$state");
}

# Function to read the library's list, if it has one.
#
# Arguments:
#   $1 - The file with the list.
#
# Usage:
#   read_list .github/coverage.txt;
read_list() {
  local list_file=$1;
  local index=0;
  local content='';
  if [ ! -f "$list_file" ]; then
    return;
  fi;
  mapfile -t LIST_LINES < "$list_file";
  for index in "${!LIST_LINES[@]}"; do
    content=${LIST_LINES[index]};
    trim content;
    if [ -n "$content" ] && ! is_comment "$content"; then
      add_entry "$((index + 1))" "$content";
    fi;
  done;
}
