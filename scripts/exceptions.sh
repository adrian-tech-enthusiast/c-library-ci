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

# @file exceptions.sh
# @brief Checks that each function that breaks a rule on purpose is named, and stands in its own header.
#
# forms.sh refuses a "..." in the parameters of a function, and every __attribute__. A function that
# is safer with both, such as one for messages, stands in RULE_EXCEPTIONS of library.conf and in the
# header word_rule_exceptions.h. This script holds the two together, so that no exception comes
# without a line in the settings, and none stays when nothing needs it any more. It prints each
# problem, and ends with 1 when there is one.
#
# @usage
#   exceptions.sh 'word_log_text' include/word_rule_exceptions.h include/*.h
#
# Arguments:
#   $1    - The functions of RULE_EXCEPTIONS, separated by spaces; empty for none.
#   $2    - The header that declares them.
#   $3... - All headers of include/.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

# Find this script's folder, and load the functions.
script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/code.sh" || exit 1;

# Function to find the name of the function that a statement declares. It stands before the last
# parenthesis outside the others: one before it belongs to an attribute.
#
# Arguments:
#   $1 - The index of the statement's first token.
#   $2 - The index of the mark that ends it.
#
# Usage:
#   find_declaration 12 20;
find_declaration() {
  local start=$1;
  local end=$2;
  local index=0;
  DECLARED_NAME='';
  for ((index = start; index < end; index++)); do
    if [ "${CODE_TEXTS[index]}" = '(' ]; then
      DECLARED_NAME=${CODE_TEXTS[index - 1]};
      DECLARED_LINE=${CODE_LINES[index - 1]};
      LAST_PARAMETER=${CODE_TEXTS[PARTNERS[index] - 1]};
      index=${PARTNERS[index]};
    fi;
  done;
}

# Function to check a function where a header declares it.
#
# Arguments:
#   $1 - The header.
#
# Usage:
#   check_declaration include/word.h;
check_declaration() {
  local file=$1;
  if [ "$file" != "$EXCEPTIONS_HEADER" ]; then
    if [ -n "${IS_EXCEPTION[$DECLARED_NAME]:-}" ]; then
      report "$DECLARED_LINE" "declare $DECLARED_NAME() in $EXCEPTIONS_HEADER, and only there: it breaks a rule on purpose.";
    fi;
    return;
  fi;
  IS_DECLARED[$DECLARED_NAME]=1;
  if [ -z "${IS_EXCEPTION[$DECLARED_NAME]:-}" ]; then
    report "$DECLARED_LINE" "declare $DECLARED_NAME() in another header: RULE_EXCEPTIONS of library.conf doesn't name it.";
  elif [ "$LAST_PARAMETER" != '...' ]; then
    report "$DECLARED_LINE" "declare $DECLARED_NAME() in another header, and take it out of RULE_EXCEPTIONS: without a ... it breaks no rule.";
  fi;
}

# Function to check the functions that a header declares.
#
# Arguments:
#   $1 - The header.
#
# Usage:
#   check_header include/word.h;
check_header() {
  local file=$1;
  local number=0;
  read_code "$file" || exit 1;
  for number in "${!STATEMENT_STARTS[@]}"; do
    find_declaration "${STATEMENT_STARTS[number]}" "${STATEMENT_ENDS[number]}";
    if [ -n "$DECLARED_NAME" ]; then
      check_declaration "$file";
    fi;
  done;
  if [ "${#PROBLEMS[@]}" -gt 0 ]; then
    print_problems "$file";
    STATUS=1;
  fi;
}

EXCEPTION_NAMES=$1;
EXCEPTIONS_HEADER=$2;
shift 2;
STATUS=0;
LINES_ABOVE=0;
declare -A IS_EXCEPTION=();
declare -A IS_DECLARED=();
for name in $EXCEPTION_NAMES; do
  IS_EXCEPTION[$name]=1;
done;
for header in "$@"; do
  check_header "$header";
done;
for name in $EXCEPTION_NAMES; do
  if [ -z "${IS_DECLARED[$name]:-}" ]; then
    echo "library.conf: RULE_EXCEPTIONS names $name, and $EXCEPTIONS_HEADER doesn't declare it.";
    STATUS=1;
  fi;
done;
exit "$STATUS";
