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

# @file linters.sh
# @brief Lists what clang-tidy and cppcheck find in C files.
#
# linters.txt holds the checks. Each finding is printed with its file and line,
# and with the name of the check. A file that one of the tools can't read is a
# finding too: it would hide what is in it.
#
# Both tools have to be the versions below. Another one knows other checks, or
# the same ones find more, and a library would fail without a change.
#
# @usage
#   linters.sh <checks that are off> <files> -- <flags>
#
# Arguments:
#   checks   the names of the checks to leave out, separated by spaces; empty for
#            none
#   files    the sources, from the library's folder, which is the current one. The
#            library's headers are looked at with the sources that include them, so
#            a finding there comes once for each of these
#   flags    the compiler's flags that say how to read a file: -std, -I, -D and
#            -march
#
# It ends with 1 when there is a finding, and when it can't do its work.

# Each byte is a character.
export LC_ALL=C;

TIDY_VERSION='21.1';
CPPCHECK_VERSION='2.19';
# A line of either tool: file, line, column, message and check.
FINDING_PATTERN='^(.+):([0-9]+):[0-9]+: (warning|error): (.*) \[([^][]+)\]$';
# A folder in a path that is left again, as in src/../include/reader.h.
PARENT_PATTERN='^(.*/|)[^/]+/\.\./(.*)$';
# What the tools say about a file that they can't read: an error of the compiler in
# clang-tidy, and one of these in cppcheck.
COMPILER_ERROR_PATTERN='error: .* \[clang-diagnostic-[^][]+\]';
UNREADABLE_CHECKS=' syntaxError unknownMacro internalAstError internalError ';

declare -A IS_CHECK_ON=();    # 1 for each check that is on.
declare -A TIDY_CHECKS=();    # The checks of clang-tidy for "src" and for "tests".
declare -A TIDY_OPTIONS=();   # What these checks are told, in clang-tidy's form.
CPPCHECK_CHECKS='';
TIDY_COMMAND='';              # clang-tidy, or the name that Ubuntu gives it.

script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/side_by_side.sh" || exit 1;

CHECKS_OFF=$1;
shift;
FILES=();
while [ $# -gt 0 ] && [ "$1" != '--' ]; do
  FILES+=("$1");
  shift;
done;
shift;
TIDY_FLAGS=("$@");

# Function to turn on a check of clang-tidy for one part of the library.
#
# Arguments:
#   $1 - The part: "src" or "tests".
#   $2 - The check.
#   $3 - Its options, in clang-tidy's form; empty for none.
#
# Usage:
#   add_tidy_check tests misc-no-recursion '';
add_tidy_check() {
  local part=$1;
  local check=$2;
  local options=$3;
  TIDY_CHECKS[$part]+=",$check";
  if [ -n "$options" ]; then
    TIDY_OPTIONS[$part]+="${TIDY_OPTIONS[$part]:+, }$options";
  fi;
}

# Function to read linters.txt into the variables above, without the checks that
# are off.
#
# Usage:
#   read_checks;
read_checks() {
  local line='';
  local tool='';
  local check='';
  local place='';
  local options='';
  local known_checks=' ';
  while IFS= read -r line; do
    if [[ -z "$line" || "$line" == '#'* ]]; then
      continue;
    fi;
    IFS='|' read -r tool check place options <<< "${line// | /|}";
    known_checks+="$check ";
    if [[ " $CHECKS_OFF " == *" $check "* ]]; then
      continue;
    fi;
    IS_CHECK_ON[$check]=1;
    if [ "$tool" = 'cppcheck' ]; then
      CPPCHECK_CHECKS+=" $check";
      continue;
    fi;
    if [ "$place" != 'tests' ]; then
      add_tidy_check src "$check" "$options";
    fi;
    if [ "$place" != 'src' ]; then
      add_tidy_check tests "$check" "$options";
    fi;
  done < "$SCRIPTS_PATH/linters.txt";

  # A wrong name would turn nothing off, and nobody would see it.
  for check in $CHECKS_OFF; do
    if [[ "$known_checks" != *" $check "* ]]; then
      fail "there is no check with the name $check. These are the ones:$known_checks";
    fi;
  done;
}

# Function to find the two tools, each in its version.
#
# Usage:
#   find_tools;
find_tools() {
  local command='';
  local version='';
  for command in clang-tidy-21 clang-tidy; do
    version=$("$command" --version 2> /dev/null);
    if [[ "$version" == *"version $TIDY_VERSION."* ]]; then
      TIDY_COMMAND=$command;
      break;
    fi;
  done;
  if [ -z "$TIDY_COMMAND" ]; then
    fail "clang-tidy $TIDY_VERSION is not installed.";
  fi;
  version=$(cppcheck --version 2> /dev/null);
  if [[ "$version" != "Cppcheck $CPPCHECK_VERSION"* ]]; then
    fail "cppcheck $CPPCHECK_VERSION is not installed.";
  fi;
}

# Function to print the findings that count: those of the checks in linters.txt, in
# the library's own files.
#
# It reads the messages of a tool.
#
# Usage:
#   print_findings <<< "$output";
print_findings() {
  local line='';
  local file='';
  local check='';
  local message='';
  while IFS= read -r line; do
    if [[ ! "$line" =~ $FINDING_PATTERN ]]; then
      continue;
    fi;
    file=${BASH_REMATCH[1]#"$PWD/"};
    check=${BASH_REMATCH[5]};
    message="${BASH_REMATCH[2]}: ${BASH_REMATCH[4]}";

    # clang-tidy names a header with the folder that includes it.
    while [[ "$file" =~ $PARENT_PATTERN ]]; do
      file=${BASH_REMATCH[1]}${BASH_REMATCH[2]};
    done;
    message="$file:$message";
    if [[ "$line" =~ $COMPILER_ERROR_PATTERN || "$UNREADABLE_CHECKS" == *" $check "* ]]; then
      echo "$message [$check: the tool can't read this]";
    elif [[ -n "${IS_CHECK_ON[$check]:-}" && "$file" =~ ^(include|src|tests)/ ]]; then
      echo "$message [$check]";
    fi;
  done;
}

# Function to let both tools look at one source.
#
# Arguments:
#   $1 - The source.
#
# Returns:
#   1 when a tool can't do its work.
#
# Usage:
#   check_file src/reader.c;
check_file() {
  local file=$1;
  local part='src';
  local output='';
  if [[ "$file" == tests/* ]]; then
    part='tests';
  fi;
  if [ -n "${TIDY_CHECKS[$part]:-}" ]; then
    # The first word turns off what clang-tidy has on by itself.
    output=$("$TIDY_COMMAND" --quiet --checks="-*${TIDY_CHECKS[$part]}" --config="{CheckOptions: {${TIDY_OPTIONS[$part]:-}}}" --header-filter='.*' "$file" -- "${TIDY_FLAGS[@]}" 2>&1);
    if [ $? -ne 0 ] && [[ ! "$output" =~ $COMPILER_ERROR_PATTERN ]]; then
      echo "$output" >&2;
      return 1;
    fi;
    print_findings <<< "$output";
  fi;
  if [ -n "$CPPCHECK_CHECKS" ]; then
    output=$(cppcheck --quiet --enable=style,warning,portability --suppress=missingInclude --suppress=missingIncludeSystem --template='{file}:{line}:0: warning: {message} [{id}]' "${CPPCHECK_FLAGS[@]}" "$file" 2>&1);
    if [ $? -ne 0 ]; then
      echo "$output" >&2;
      return 1;
    fi;
    print_findings <<< "$output";
  fi;
}

read_checks;
find_tools;

# cppcheck knows fewer flags, and reads each standard of C.
CPPCHECK_FLAGS=();
for flag in "${TIDY_FLAGS[@]}"; do
  if [[ "$flag" =~ ^-(I|D) ]]; then
    CPPCHECK_FLAGS+=("$flag");
  fi;
done;

check_side_by_side check_file "${FILES[@]}";
print_results || exit 1;
