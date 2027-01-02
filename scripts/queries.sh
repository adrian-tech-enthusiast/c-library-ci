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

# @file queries.sh
# @brief Lists what clang-query finds in C files: the rules that need the type of a name.
#
# queries.txt holds the questions. Each finding is printed once, with its file and line, and with the
# name of the check. A file that clang can't read is a finding too: it would hide what is in it.
#
# clang-query has to be the version below, for the same reason as in linters.sh.
#
# @usage
#   queries.sh <checks that are off> <exceptions> <files> -- <flags>
#
# Arguments:
#   checks      the names of the checks to leave out, separated by spaces; empty for none. The names
#               of linters.txt may be there too
#   exceptions  the names that a check lets through, a line for each: the check, a space, and the
#               name, such as "public-int console_run". For a parameter it is the function with it,
#               "count-int console_write.length"; for a field its name alone. Empty for none
#   files       the sources and the headers, from the library's folder, which is the current one.
#               A finding in another folder than theirs is left out
#   flags       the compiler's flags that say how to read a file: -std, -I, -D and -march
#
# It ends with 1 when there is a finding, and when it can't do its work. An exception that no finding
# needs is a finding.

# Each byte is a character.
export LC_ALL=C;

QUERY_VERSION='21.1';
# The line of queries.txt that starts a check.
CHECK_PATTERN='^#: ([a-z-]+) \| (include|all) \| (.+)$';
# An answer of clang-query: file, line, column and check. The code stands on the next line.
ANSWER_PATTERN='^(.+):([0-9]+):([0-9]+): note: "([a-z-]+)" binds here$';
CODE_PATTERN='^ *[0-9]+ \| (.*)$';
# What clang says about a file that it can't read.
UNREADABLE_PATTERN='^(.+):([0-9]+):[0-9]+: (fatal error|error): (.+)$';
# A file that a check can look at.
FOLDER_PATTERN='^(include|src|tests)/';
# What bind() calls the function that a parameter belongs to.
FUNCTION_NAME='function';
# What bind() calls the function that a call names.
CALLEE_NAME='callee';
# The name of a function in front of its parameters.
FUNCTION_PATTERN='([A-Za-z0-9_]+)\(';
# A parameter, a field, a variable or a function of the type int.
INT_PATTERN='^[A-Za-z_ ]*int \*?([A-Za-z0-9_]+)(\(?)';
# The same with the type of an enum.
ENUM_PATTERN='^[A-Za-z_ ]*enum [A-Za-z0-9_]+ \*?([A-Za-z0-9_]+)(\(?)';
# A pointer to a function, and one to a function that returns an int.
CALLBACK_PATTERN='^[^(]* \(\*';
INT_CALLBACK_PATTERN='^[a-z ]*int \(\*+([A-Za-z0-9_]+)';
# A number that is written there, and not one that a macro stands for.
NUMBER_PATTERN='^([0-9][0-9A-Za-z]*)';
# The size of a type, such as sizeof(double).
SIZE_PATTERN='^(sizeof *\([^)]*\))';
# A variable, a field or a call that stands in a condition, without what the call gets.
VALUE_PATTERN='^(\**[A-Za-z0-9_.>-]+)(\(?)';

declare -A CHECK_PLACES=();     # Where a check looks: "include" or "all".
declare -A CHECK_MESSAGES=();   # What it says.
declare -A IS_ASKED_ABOUT=();   # 1 for each folder that a given file is in, such as "tests".
declare -A IS_EXCEPTION=();     # 1 for each "check name" that is let through.
declare -A IS_NEEDED=();        # 1 for each exception that a finding had.
QUERY_COMMAND='';               # clang-query, or the name that Ubuntu gives it.

script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/side_by_side.sh" || exit 1;

CHECKS_OFF=$1;
EXCEPTIONS=$2;
shift 2;
FILES=();
while [ $# -gt 0 ] && [ "$1" != '--' ]; do
  # A finding belongs to one of these folders. In another file, nobody would see it.
  if [[ ! "$1" =~ $FOLDER_PATTERN ]]; then
    echo "Error: queries.sh looks at the files of include/, src/ and tests/, and not at \"$1\"." >&2;
    exit 1;
  fi;
  FILES+=("$1");
  IS_ASKED_ABOUT[${1%%/*}]=1;
  shift;
done;
shift;
QUERY_FLAGS=("$@");

# Function to read the checks of queries.txt into the variables above, without those that are off.
# Each question has to belong to one, or its answers would go unseen.
#
# Usage:
#   read_checks;
read_checks() {
  local line='';
  local check='';
  local questions='';
  local known_checks=" $FUNCTION_NAME $CALLEE_NAME ";
  questions=$(< "$SCRIPTS_PATH/queries.txt") || fail "cannot read queries.txt.";
  while IFS= read -r line; do
    if [[ ! "$line" =~ $CHECK_PATTERN ]]; then
      continue;
    fi;
    check=${BASH_REMATCH[1]};
    if [[ "$questions" != *"bind(\"$check\")"* ]]; then
      fail "queries.txt names the check $check, and no question of it binds this name.";
    fi;
    known_checks+="$check ";
    if [[ " $CHECKS_OFF " != *" $check "* ]]; then
      CHECK_PLACES[$check]=${BASH_REMATCH[2]};
      CHECK_MESSAGES[$check]=${BASH_REMATCH[3]};
    fi;
  done <<< "$questions";
  while IFS='"' read -r _ check _; do
    if [[ "$known_checks" != *" $check "* ]]; then
      fail "queries.txt binds the name $check, and no line \"#: $check | ...\" says what it is.";
    fi;
  done < <(grep -oE 'bind\("[^"]*"\)' <<< "$questions");
}

# Function to find clang-query, in its version.
#
# Usage:
#   find_tool;
find_tool() {
  local command='';
  local version='';
  for command in clang-query-21 clang-query; do
    version=$("$command" --version 2> /dev/null);
    if [[ "$version" == *"version $QUERY_VERSION."* ]]; then
      QUERY_COMMAND=$command;
      return 0;
    fi;
  done;
  fail "clang-query $QUERY_VERSION is not installed. Ubuntu has it in the package clang-tools-21.";
}

# Function to tell whether a check looks at a file. A header in another folder than the given files
# is left out: a test includes the public ones, and these are read with the library's own files.
#
# Arguments:
#   $1 - The check.
#   $2 - The file, from the library's folder.
#
# Returns:
#   0 when it does. 1 for a header of another library too, and for a check that is off.
#
# Usage:
#   if is_looked_at public-int include/reader.h; then
is_looked_at() {
  # A path from the root, as that of a header outside of the library's folder, has no first folder.
  if [[ ! "$2" =~ $FOLDER_PATTERN || -z "${IS_ASKED_ABOUT[${2%%/*}]:-}" ]]; then
    return 1;
  fi;
  case "${CHECK_PLACES[$1]:-}" in
    include) [[ "$2" == include/* ]] ;;
    all) return 0 ;;
    *) return 1 ;;
  esac;
}

# Function to print the name of what was found.
#
# Arguments:
#   $1 - The check.
#   $2 - The code from the place where it was found.
#   $3 - The code before it on the line.
#
# Outputs:
#   "console_run" for a function, "length" for a parameter or a field, and "save()" for a value in a
#   condition.
#
# Returns:
#   1 when the line shows that this is no finding: a pointer to a function that returns something else
#   than an int, a number that a macro stands for, or the 0 of {0}, which sets a whole struct.
#
# Usage:
#   name=$(print_name count-int 'int length;' '  ');
print_name() {
  local check=$1;
  local code=$2;
  local before=$3;
  local call='';
  local pattern=$VALUE_PATTERN;
  case "$check" in
    public-int)
      pattern=$FUNCTION_PATTERN;
      if [[ "$code" =~ $CALLBACK_PATTERN ]]; then
        pattern=$INT_CALLBACK_PATTERN;
      fi;
      ;;
    "$FUNCTION_NAME" | own-answer) pattern=$FUNCTION_PATTERN ;;
    count-int) pattern=$INT_PATTERN ;;
    flag-int)
      pattern=$INT_PATTERN;
      call='()';
      ;;
    question-enum)
      pattern=$ENUM_PATTERN;
      call='()';
      ;;
    *-from-number) pattern=$NUMBER_PATTERN ;;
    size-of-type) pattern=$SIZE_PATTERN ;;
    *) call='()' ;;
  esac;
  if [[ "$code" =~ $pattern ]]; then
    echo "${BASH_REMATCH[1]}${BASH_REMATCH[2]:+$call}";
  elif [[ "$pattern" == "$INT_CALLBACK_PATTERN" || "$pattern" == "$NUMBER_PATTERN" ]]; then
    return 1;
  fi;
  [[ "$check" != *-from-number || "$before" != *'{' || "$code" != '0}'* ]];
}

# Function to tell whether a call names a function that the library can change for it. A test calls a
# public function for what it does, so only the functions of the tests themselves count there.
#
# Arguments:
#   $1 - The file with the call.
#   $2 - The file with the function.
#
# Returns:
#   0 when it does. 1 for a function of another library or of C.
#
# Usage:
#   if is_own_function src/reader.c include/reader.h; then
is_own_function() {
  if [[ "$1" == tests/* ]]; then
    [[ "$2" == tests/* ]];
  else
    [[ "$2" =~ $FOLDER_PATTERN ]];
  fi;
}

# Function to print one answer: check, file, line and name, separated by tabs. It prints nothing
# when the check doesn't look at this file, and for a call of another library's function.
#
# Arguments:
#   $1 - The check; empty for none.
#   $2 - The file.
#   $3 - The line.
#   $4 - The name.
#   $5 - The function that a parameter belongs to; empty for anything else.
#   $6 - The file of the function that a call names; empty for anything else.
#
# Usage:
#   print_answer count-int include/console.h 12 length console_write '';
print_answer() {
  if [ -n "$6" ] && ! is_own_function "$2" "$6"; then
    return 0;
  fi;
  if [ -n "$1" ] && is_looked_at "$1" "$2"; then
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${5:+$5.}$4";
  fi;
}

# Function to print the answers that count (see print_answer).
#
# It reads what clang-query says: for each match a line "Match #1:", and for each bind() a line with
# the place, and the code under it.
#
# Usage:
#   print_answers <<< "$output";
print_answers() {
  local line='';
  local check='';
  local file='';
  local number='';
  local name='';
  local function_name='';
  local callee_file='';
  local bound='';
  local bound_line='';
  local before='';
  local column=0;
  while IFS= read -r line; do
    if [[ "$line" == 'Match #'* ]]; then
      print_answer "$check" "$file" "$number" "$name" "$function_name" "$callee_file";
      check='';
      function_name='';
      callee_file='';
    elif [[ "$line" =~ $ANSWER_PATTERN ]]; then
      bound=${BASH_REMATCH[4]};
      column=${BASH_REMATCH[3]};
      bound_line=${BASH_REMATCH[2]};
      shorten_path "${BASH_REMATCH[1]#"$PWD/"}";
      if [ "$bound" = "$CALLEE_NAME" ]; then
        callee_file=$SHORT_PATH;
      elif [ "$bound" != "$FUNCTION_NAME" ]; then
        check=$bound;
        number=$bound_line;
        file=$SHORT_PATH;
      fi;
    elif [[ -n "$bound" && "$line" =~ $CODE_PATTERN ]]; then
      before=${BASH_REMATCH[1]:0:column-1};
      line=${BASH_REMATCH[1]:column-1};
      if [ "$bound" = "$FUNCTION_NAME" ]; then
        function_name=$(print_name "$bound" "$line" "$before");
      else
        name=$(print_name "$bound" "$line" "$before") || check='';
      fi;
      bound='';
    fi;
  done;
  print_answer "$check" "$file" "$number" "$name" "$function_name" "$callee_file";
}

# Function to ask all questions about one file.
#
# clang-query answers as far as it understands a file, and ends without an error. So each word of
# clang counts: the warnings are off. With __NO_CTYPE, isdigit() and its like are the functions
# that they look like.
#
# Arguments:
#   $1 - The file.
#
# Returns:
#   1 when clang-query can't do its work.
#
# Usage:
#   check_file src/reader.c;
check_file() {
  local file=$1;
  local errors_path="$RESULTS_PATH/errors-$BASHPID";
  local output='';
  local status=0;
  local line='';
  local number='';
  local message='';
  local unreadable_count=0;
  output=$("$QUERY_COMMAND" -f "$SCRIPTS_PATH/queries.txt" "$file" -- -w -D__NO_CTYPE "${QUERY_FLAGS[@]}" 2> "$errors_path");
  status=$?;
  while IFS= read -r line; do
    if [[ "$line" =~ $UNREADABLE_PATTERN ]]; then
      number=${BASH_REMATCH[2]};
      message=${BASH_REMATCH[4]};
      shorten_path "${BASH_REMATCH[1]#"$PWD/"}";
      printf 'unreadable\t%s\t%s\t%s\n' "$SHORT_PATH" "$number" "$message";
      unreadable_count=$((unreadable_count + 1));
    fi;
  done < "$errors_path";
  if [ "$status" -ne 0 ] || { [ -s "$errors_path" ] && [ "$unreadable_count" -eq 0 ]; }; then
    echo "$file: clang-query $QUERY_VERSION ended with $status:" >&2;
    grep -E '^[0-9]+:[0-9]+: ' <<< "$output" >&2;
    cat "$errors_path" >&2;
    return 1;
  fi;
  print_answers <<< "$output";
}

# Function to read the exceptions into the variable above. One of a check that is off is left out.
#
# Usage:
#   read_exceptions;
read_exceptions() {
  local exception='';
  while IFS= read -r exception; do
    if [ -n "${CHECK_PLACES[${exception%% *}]:-}" ]; then
      IS_EXCEPTION[$exception]=1;
    fi;
  done < <(grep -v '^$' <<< "$EXCEPTIONS");
}

# Function to print the findings, each one once: a header comes with every file that includes it.
#
# Returns:
#   1 when there is one.
#
# Usage:
#   print_findings || exit 1;
print_findings() {
  local check='';
  local file='';
  local line='';
  local name='';
  local message='';
  local status=0;
  while IFS=$'\t' read -r check file line name; do
    if [ "$check" = 'unreadable' ]; then
      message="$name [clang-query can't read this]";
    elif [ -n "${IS_EXCEPTION[$check $name]:-}" ]; then
      IS_NEEDED[$check $name]=1;
      continue;
    else
      message=${CHECK_MESSAGES[$check]/'{name}'/${name:-this}};
      message="$message [$check]";
    fi;
    echo "$file:$line: $message";
    status=1;
  done < <(print_results | sort -u -t $'\t' -k 2,2 -k 3,3n -k 1,1 -k 4,4);
  for name in "${!IS_EXCEPTION[@]}"; do
    if [ -z "${IS_NEEDED[$name]:-}" ]; then
      echo "library.conf: the check ${name%% *} finds no ${name#* } to let through. Take it out.";
      status=1;
    fi;
  done;
  return "$status";
}

read_checks;
read_exceptions;
find_tool;
check_side_by_side check_file "${FILES[@]}";
print_findings || exit 1;
