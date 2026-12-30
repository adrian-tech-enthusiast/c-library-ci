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

# @file tokens.sh
# @brief Splits C files into tokens, for the checks of the code.
#
# read_tokens() reads a file and fills three arrays. split_lines() fills them from
# the lines that are in FILE_LINES already. The same index means the same token:
#   TOKEN_KINDS   word, number, string, character, mark, comment or directive,
#                 which is a line that starts with #
#   TOKEN_TEXTS   the token as it stands in the file, with its line ends
#   TOKEN_LINES   the line where it starts, counted from 1
#
# Spaces are not kept. A comment or a text that never ends is no token: its
# first mark is one, and what follows is code.
#
# check_each_block() gives the code of a file to a check in FILE_LINES. A C file is one block.
# A README has as many as it has blocks in C, so its examples get the same checks.
#
# With SPLITS_DIRECTIVES=1, the tokens of a directive follow it, without the #. They
# stand on the lines that its text has.
#
# A script that loads this file sets LC_ALL=C first. Then each byte is a
# character, and a letter is one of A to Z and a to z.
#
# @usage
#   source tokens.sh;

# Whether the tokens of a directive are wanted one by one. A script sets it to 1
# after it has loaded this file.
SPLITS_DIRECTIVES=0;

# How many lines of the file stand above FILE_LINES: some for a block of a README, and none
# for a C file. A check adds them to the number of each line that it names.
LINES_ABOVE=0;

# The start and the end of a block in a README, and the start of one in C.
FENCE_PATTERN='^[[:blank:]]*```';
CODE_FENCE_PATTERN='^[[:blank:]]*```[cC][[:blank:]]*$';

# What the kinds with a pattern of their own look like. A \ takes the character
# after it along, also when that is the end of the line.
DIRECTIVE_PATTERN='^[[:blank:]]*#';
NUMBER_PATTERN='^\.?[0-9]([eEpP][+-]|[A-Za-z0-9_.])*';
STRING_PATTERN='^"([^"\'$'\n'']|\\.)*"';
CHARACTER_PATTERN="^'([^'\\"$'\n'"]|\\\\.)*'";

# Function to add a token to the arrays.
#
# Arguments:
#   $1 - Its kind.
#   $2 - Its text.
#   $3 - The line where it starts.
#
# Usage:
#   add_token word 'int' 12;
add_token() {
  TOKEN_KINDS+=("$1");
  TOKEN_TEXTS+=("$2");
  TOKEN_LINES+=("$3");
}

# Function to add a token that is on one line, and to go on after it.
#
# Arguments:
#   $1 - Its kind.
#   $2 - Its text, which LINE_REST starts with.
#
# Usage:
#   take_token mark ';';
take_token() {
  local kind=$1;
  local text=$2;
  add_token "$kind" "$text" "$LINE_NUMBER";
  LINE_REST=${LINE_REST:${#text}};
}

# Function to take a line that starts with #, with the lines it goes on over.
#
# Usage:
#   take_directive;
take_directive() {
  local text=$LINE_REST;
  local last_line=$LINE_NUMBER;
  while [[ "$text" == *\\ && "$last_line" -lt "${#FILE_LINES[@]}" ]]; do
    text+=$'\n'${FILE_LINES[last_line]};
    last_line=$((last_line + 1));
  done;
  add_token directive "$text" "$LINE_NUMBER";
  DIRECTIVE_END=$last_line;
  if [ "$SPLITS_DIRECTIVES" -eq 1 ]; then
    LINE_REST=${LINE_REST#*'#'};
  else
    LINE_REST='';
    LINE_NUMBER=$last_line;
  fi;
}

# Function to take a comment that starts with /*, over all of its lines.
#
# Usage:
#   take_comment;
take_comment() {
  local text=$LINE_REST;
  local last_line=$LINE_NUMBER;
  local last_text=${LINE_REST:2};
  while [[ "$last_text" != *'*/'* && "$last_line" -lt "${#FILE_LINES[@]}" ]]; do
    last_text=${FILE_LINES[last_line]};
    text+=$'\n'$last_text;
    last_line=$((last_line + 1));
  done;
  if [[ "$last_text" != *'*/'* ]]; then
    take_token mark '/';
    return;
  fi;
  LINE_REST=${last_text#*'*/'};
  add_token comment "${text%"$LINE_REST"}" "$LINE_NUMBER";
  LINE_NUMBER=$last_line;
}

# Function to take a text or a character with its quotes. A \ at the end of a
# line carries it over to the next one.
#
# Arguments:
#   $1 - "string" or "character".
#   $2 - The pattern of the whole token.
#
# Usage:
#   take_quoted string "$STRING_PATTERN";
take_quoted() {
  local kind=$1;
  local pattern=$2;
  local text=$LINE_REST;
  local last_line=$LINE_NUMBER;
  while [[ ! "$text" =~ $pattern && "$text" == *\\ && "$last_line" -lt "${#FILE_LINES[@]}" ]]; do
    text+=$'\n'${FILE_LINES[last_line]};
    last_line=$((last_line + 1));
  done;
  if [[ ! "$text" =~ $pattern ]]; then
    take_token mark "${LINE_REST:0:1}";
    return;
  fi;
  add_token "$kind" "${BASH_REMATCH[0]}" "$LINE_NUMBER";
  LINE_REST=${text:${#BASH_REMATCH[0]}};
  LINE_NUMBER=$last_line;
}

# Function to take the next token of the line, or the spaces before it.
#
# Usage:
#   take_next_token;
take_next_token() {
  local spaces='';
  case "$LINE_REST" in
    [[:space:]]*)
      spaces=${LINE_REST%%[![:space:]]*};
      LINE_REST=${LINE_REST:${#spaces}};
      ;;
    [A-Za-z_]*) take_token word "${LINE_REST%%[!A-Za-z0-9_]*}" ;;
    '//'*) take_token comment "$LINE_REST" ;;
    '/*'*) take_comment ;;
    '"'*) take_quoted string "$STRING_PATTERN" ;;
    "'"*) take_quoted character "$CHARACTER_PATTERN" ;;
    [0-9]* | .[0-9]*)
      [[ "$LINE_REST" =~ $NUMBER_PATTERN ]];
      take_token number "${BASH_REMATCH[0]}";
      ;;
    '...'* | '<<='* | '>>='*) take_token mark "${LINE_REST:0:3}" ;;
    '->'* | '++'* | '--'* | '<<'* | '>>'* | '&&'* | '||'* | [-+*/%\&\|^\<\>=!]=*) take_token mark "${LINE_REST:0:2}" ;;
    *) take_token mark "${LINE_REST:0:1}" ;;
  esac;
}

# Function to read the lines of a file into FILE_LINES, as they are.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   read_plain_lines src/csv.c || exit 1;
read_plain_lines() {
  local file=$1;
  mapfile -t FILE_LINES < "$file";
  if [ $? -ne 0 ]; then
    echo "Error: cannot read $file." >&2;
    return 1;
  fi;
}

# Function to read the lines of a file into FILE_LINES. CR LF, and a CR alone,
# end a line too.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   read_file_lines src/csv.c || exit 1;
read_file_lines() {
  local file=$1;
  local text='';
  read_plain_lines "$file" || return 1;
  if [[ "${FILE_LINES[*]}" == *$'\r'* ]]; then
    text=$(printf '%s\n' "${FILE_LINES[@]}");
    text=${text//$'\r\n'/$'\n'};
    text=${text//$'\r'/$'\n'};
    mapfile -t FILE_LINES <<< "$text";
  fi;
}

# Function to give the code of a file to a check, which finds it in FILE_LINES: the whole of a
# C file, and each C block of a README on its own. The spaces in front of a block, such as in a
# list, aren't part of its code. The lines of the file are in FILE_LINES already.
#
# Arguments:
#   $1 - The file.
#   $2 - The function that checks one block. It gets no arguments.
#
# Usage:
#   check_each_block README.md check_code;
check_each_block() {
  local file=$1;
  local check=$2;
  local file_lines=("${FILE_LINES[@]}");
  local number=0;
  local line='';
  local indent='';
  local is_code=0;
  LINES_ABOVE=0;
  if [[ "$file" != *.md ]]; then
    "$check";
    return;
  fi;
  FILE_LINES=();
  for number in "${!file_lines[@]}"; do
    line=${file_lines[number]};
    if [[ "$is_code" -eq 1 && ! "$line" =~ $FENCE_PATTERN ]]; then
      FILE_LINES+=("${line#"$indent"}");
      continue;
    fi;
    if [ "$is_code" -eq 1 ]; then
      "$check";
      FILE_LINES=();
      is_code=0;
    elif [[ "$line" =~ $CODE_FENCE_PATTERN ]]; then
      is_code=1;
      indent=${line%%'`'*};
      LINES_ABOVE=$((number + 1));
    fi;
  done;
  # A block without an end goes on to the end of the file.
  if [ "$is_code" -eq 1 ]; then
    "$check";
  fi;
}

# Function to split the lines in FILE_LINES into the three arrays.
#
# Usage:
#   split_lines;
split_lines() {
  TOKEN_KINDS=();
  TOKEN_TEXTS=();
  TOKEN_LINES=();
  DIRECTIVE_END=0;

  # LINE_REST is what is left of the line LINE_NUMBER. The first line has the
  # index 0, so LINE_NUMBER is also the index of the line after it.
  LINE_NUMBER=0;
  while [ "$LINE_NUMBER" -lt "${#FILE_LINES[@]}" ]; do
    LINE_REST=${FILE_LINES[LINE_NUMBER]};
    LINE_NUMBER=$((LINE_NUMBER + 1));
    if [[ "$LINE_NUMBER" -gt "$DIRECTIVE_END" && "$LINE_REST" =~ $DIRECTIVE_PATTERN ]]; then
      take_directive;
    fi;
    while [ -n "$LINE_REST" ]; do
      take_next_token;
    done;
  done;
}

# Function to split a C file into the three arrays.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   read_tokens src/csv.c || exit 1;
read_tokens() {
  local file=$1;
  read_file_lines "$file" || return 1;
  split_lines;
}
