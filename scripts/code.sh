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

# @file code.sh
# @brief Reads the parts of a C file, for the checks of the code.
#
# find_code() fills these arrays from the lines in FILE_LINES, and read_code() reads them
# from a file first:
#   CODE_KINDS, CODE_TEXTS, CODE_LINES     the tokens without the notes, from the
#                                          index CODE_START to before CODE_END
#   DIRECTIVE_TEXTS, DIRECTIVE_LINES       the lines that start with #
#   NOTE_LINES                             1 for each line with a note
#   COMMENT_LINES                          1 for each line with a comment
#   PARTNERS                               the partner of each bracket
#   IS_LIST                                1 for a { that starts a list of values
#   STATEMENT_STARTS, STATEMENT_ENDS       the indexes of each statement
#   FUNCTION_NAMES, FUNCTION_STARTS, FUNCTION_ENDS
#                                          the indexes of each function with a
#                                          body: its name, its { and its }
#
# A check calls report() for each problem, and print_problems() at the end.
#
# @usage
#   source code.sh;

# Where the code starts in the CODE_ arrays. Two empty tokens stand before it,
# because a rule looks up to two tokens back.
CODE_START=2;

# A file of the library, and not one of its tests.
LIBRARY_PATH_PATTERN='(^|/)(src|include)/';
# A function that answers yes or no, a question, has one of these words in its name.
QUESTION_PATTERN='(^|_)(is|are|has|have|can)(_|$)';

# The words beside a type that aren't one.
declare -A IS_QUALIFIER=([const]=1 [volatile]=1 [restrict]=1 [register]=1 [static]=1);
# The words of a type. A type can have more than one, so none of them is a name.
declare -A IS_TYPE_WORD=(
  [void]=1 [char]=1 [short]=1 [int]=1 [long]=1 [float]=1 [double]=1 [signed]=1
  [unsigned]=1 [_Bool]=1 [bool]=1
);

code_path=$(readlink -f "${BASH_SOURCE[0]}");
source "${code_path%/*}/tokens.sh" || exit 1;

# Function to keep a problem of the file.
#
# Arguments:
#   $1 - The line.
#   $2 - What to write there.
#
# Usage:
#   report 12 'write one statement on each line.';
report() {
  local line=$1;
  local problem=$2;
  PROBLEMS+=("$line"$'\t'"$problem");
}

# Function to mark a line of a note.
#
# Arguments:
#   $1 - The kind of the note: comment or directive.
#   $2 - The line.
#
# Usage:
#   mark_note comment 12;
mark_note() {
  local kind=$1;
  local line=$2;
  NOTE_LINES[line]=1;
  if [ "$kind" = 'comment' ]; then
    COMMENT_LINES[line]=1;
  fi;
}

# Function to keep the tokens that are code apart from the notes: the comments
# and the lines that start with #.
#
# It fills CODE_KINDS, CODE_TEXTS and CODE_LINES, sets CODE_END to the index
# after the last token, fills DIRECTIVE_TEXTS and DIRECTIVE_LINES, and sets
# NOTE_LINES[line] for each line with a note, and COMMENT_LINES[line] for each one
# with a comment.
#
# Usage:
#   select_code;
select_code() {
  local index=0;
  local kind='';
  local text='';
  local line=0;
  CODE_KINDS=('' '');
  CODE_TEXTS=('' '');
  CODE_LINES=(0 0);
  DIRECTIVE_TEXTS=();
  DIRECTIVE_LINES=();
  NOTE_LINES=();
  COMMENT_LINES=();
  for index in "${!TOKEN_KINDS[@]}"; do
    kind=${TOKEN_KINDS[index]};
    text=${TOKEN_TEXTS[index]};
    line=${TOKEN_LINES[index]};
    if [[ "$kind" != 'comment' && "$kind" != 'directive' ]]; then
      CODE_KINDS+=("$kind");
      CODE_TEXTS+=("$text");
      CODE_LINES+=("$line");
      continue;
    fi;
    if [ "$kind" = 'directive' ]; then
      DIRECTIVE_TEXTS+=("$text");
      DIRECTIVE_LINES+=("$line");
    fi;

    # A note can take several lines.
    mark_note "$kind" "$line";
    while [[ "$text" == *$'\n'* ]]; do
      text=${text#*$'\n'};
      line=$((line + 1));
      mark_note "$kind" "$line";
    done;
  done;
  CODE_END=${#CODE_TEXTS[@]};
}

# Function to tell whether a { starts a list of values, not a block. It sets
# IS_LIST[index] to 1 or 0.
#
# Arguments:
#   $1 - The index of the {. What stands before it has its partners.
#
# Usage:
#   classify_brace 17;
classify_brace() {
  local index=$1;
  local before=${CODE_TEXTS[index - 1]};
  local named=0;
  IS_LIST[index]=0;
  if [ "$before" = ')' ]; then
    # A function or a loop has a word before the (, and a cast doesn't.
    named=$((PARTNERS[index - 1] - 1));
    if [[ "${CODE_KINDS[named]}" != 'word' || "${CODE_TEXTS[named]}" == 'return' || "${CODE_TEXTS[named]}" == 'sizeof' ]]; then
      IS_LIST[index]=1;
    fi;
    return;
  fi;
  if [ "${CODE_TEXTS[index - 2]}" = 'enum' ]; then
    IS_LIST[index]=1;
    return;
  fi;
  case "$before" in
    '=' | ',' | '(' | ']' | 'enum') IS_LIST[index]=1 ;;
    '{') IS_LIST[index]=${IS_LIST[index - 1]} ;;
  esac;
}

# Function to find the partner of each bracket.
#
# It sets PARTNERS[index] for each bracket and IS_LIST[index] for each {, and
# UNPAIRED_LINE to the first line with a bracket on its own, or to 0.
#
# Usage:
#   pair_brackets;
pair_brackets() {
  local index=0;
  local start=0;
  local open_brackets=();
  PARTNERS=();
  IS_LIST=();
  UNPAIRED_LINE=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[')
        open_brackets+=("$index");
        ;;
      '{')
        classify_brace "$index";
        open_brackets+=("$index");
        ;;
      ')' | ']' | '}')
        # Without an open bracket, it is its own partner, and doesn't fit.
        start=$index;
        if [ "${#open_brackets[@]}" -gt 0 ]; then
          start=${open_brackets[-1]};
          unset 'open_brackets[-1]';
        fi;
        case "${CODE_TEXTS[start]}${CODE_TEXTS[index]}" in
          '()' | '[]' | '{}') ;;
          *)
            UNPAIRED_LINE=${CODE_LINES[index]};
            return;
            ;;
        esac;
        PARTNERS[start]=$index;
        PARTNERS[index]=$start;
        ;;
    esac;
  done;
  if [ "${#open_brackets[@]}" -gt 0 ]; then
    UNPAIRED_LINE=${CODE_LINES[open_brackets[0]]};
  fi;
}

# Function to find where each statement starts, and the mark that ends it.
#
# It fills STATEMENT_STARTS and STATEMENT_ENDS.
#
# Usage:
#   find_statements;
find_statements() {
  local index=0;
  local start=$CODE_START;
  STATEMENT_STARTS=();
  STATEMENT_ENDS=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[')
        index=${PARTNERS[index]};
        continue;
        ;;
      '{')
        if [ "${IS_LIST[index]}" -eq 1 ]; then
          index=${PARTNERS[index]};
          continue;
        fi;
        ;;
      ':')
        if [[ "${CODE_TEXTS[start]}" != 'case' && "${CODE_TEXTS[start]}" != 'default' ]]; then
          continue;
        fi;
        ;;
      ';' | '}') ;;
      *) continue ;;
    esac;

    # One of these marks alone is no statement.
    if [ "$index" -gt "$start" ]; then
      STATEMENT_STARTS+=("$start");
      STATEMENT_ENDS+=("$index");
    fi;
    start=$((index + 1));
  done;
}

# Function to find the name of each function that has a body, and its braces.
#
# It fills FUNCTION_NAMES, FUNCTION_STARTS and FUNCTION_ENDS with indexes.
#
# Usage:
#   find_functions;
find_functions() {
  local index=0;
  local end=0;
  FUNCTION_NAMES=();
  FUNCTION_STARTS=();
  FUNCTION_ENDS=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" != '{' ]; then
      continue;
    fi;
    end=${PARTNERS[index]};
    if [[ "${CODE_TEXTS[index - 1]}" == ')' && "${IS_LIST[index]}" -eq 0 ]]; then
      FUNCTION_NAMES+=("$((PARTNERS[index - 1] - 1))");
      FUNCTION_STARTS+=("$index");
      FUNCTION_ENDS+=("$end");
    fi;
    index=$end;
  done;
}

# Function to split tokens at each mark that is outside brackets.
#
# It fills PART_STARTS and PART_ENDS; an end is the index after the last token.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#   $3 - The mark.
#
# Usage:
#   split_at 12 20 ',';
split_at() {
  local start=$1;
  local end=$2;
  local mark=$3;
  local index=0;
  PART_STARTS=("$start");
  PART_ENDS=();
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[' | '{') index=${PARTNERS[index]} ;;
      "$mark")
        PART_ENDS+=("$index");
        PART_STARTS+=("$((index + 1))");
        ;;
    esac;
  done;
  PART_ENDS+=("$end");
}

# Function to read the name of a parameter into PARAMETER_NAME, and its index into
# PARAMETER_INDEX. Without a name, as in "int" and in "int (*)(int)", they are empty
# and -1.
#
# Arguments:
#   $1 - The index of the parameter's first token.
#   $2 - The index after the last one.
#
# Usage:
#   read_parameter 12 15;
read_parameter() {
  local start=$1;
  local end=$2;
  local index=0;
  local text='';
  local has_type=0;
  PARAMETER_NAME='';
  PARAMETER_INDEX=-1;
  for ((index = start; index < end; index++)); do
    text=${CODE_TEXTS[index]};
    case "$text" in
      ')' | '[' | '.'*) return ;;
      '*') ;;
      '(')
        # The name of a pointer to a function stands inside: int (*name)(int).
        if [ "${CODE_TEXTS[index + 1]}" != '*' ]; then
          index=${PARTNERS[index]};
        fi;
        ;;
      'struct' | 'union' | 'enum')
        index=$((index + 1));
        has_type=1;
        ;;
      *)
        if [[ "$has_type" -eq 1 && -z "${IS_TYPE_WORD[$text]:-}" && -z "${IS_QUALIFIER[$text]:-}" ]]; then
          PARAMETER_NAME=$text;
          PARAMETER_INDEX=$index;
          return;
        fi;
        if [ -z "${IS_QUALIFIER[$text]:-}" ]; then
          has_type=1;
        fi;
        ;;
    esac;
  done;
}

# Function to print the problems of a file by line, each one once.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   print_problems src/csv.c;
print_problems() {
  local file=$1;
  local sorted_problems='';
  local line='';
  local problem='';
  if [ "${#PROBLEMS[@]}" -eq 0 ]; then
    return 0;
  fi;
  sorted_problems=$(printf '%s\n' "${PROBLEMS[@]}" | sort -u -t $'\t' -k 1,1n -k 2);
  if [ $? -ne 0 ]; then
    echo "Error: cannot sort the problems of $file." >&2;
    return 1;
  fi;
  while IFS=$'\t' read -r line problem; do
    printf '%s:%s: %s\n' "$file" "$((line + LINES_ABOVE))" "$problem";
  done <<< "$sorted_problems";
}

# Function to find the parts of the code in FILE_LINES. When a bracket has no partner, it
# reports that and sets UNPAIRED_LINE; the parts are then missing.
#
# Usage:
#   find_code;
find_code() {
  PROBLEMS=();
  STATEMENT_STARTS=();
  STATEMENT_ENDS=();
  FUNCTION_NAMES=();
  FUNCTION_STARTS=();
  FUNCTION_ENDS=();
  split_lines;
  select_code;
  pair_brackets;
  if [ "$UNPAIRED_LINE" -gt 0 ]; then
    report "$UNPAIRED_LINE" 'a bracket has no partner; each branch of an #if must have both.';
    return 0;
  fi;
  find_statements;
  find_functions;
}

# Function to read a file, and to find its parts. It returns 1 when it can't be read.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   read_code src/csv.c || return 1;
read_code() {
  local file=$1;
  read_file_lines "$file" || return 1;
  find_code;
}
