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

# @file side_by_side.sh
# @brief Runs a check for many files, as many at once as the machine has cores, shortens the
# paths that a tool gives for them, and finds clang-tidy.
#
# @usage
#   source side_by_side.sh;
#   check_side_by_side check_file src/*.c;
#   print_results || exit 1;

TIDY_VERSION='21.1';   # Another version knows other checks, or finds more with the same ones.
TIDY_COMMAND='';       # clang-tidy, or the name that Ubuntu gives it. find_tidy() sets it.
# A folder in a path that is left again, as in src/../include/reader.h. ".." itself is none.
PARENT_PATTERN='^(.*/|)[^/]*[^/.][^/]*/\.\./(.*)$';

# Function to end the script with a message.
#
# Arguments:
#   $1 - What failed.
#
# Usage:
#   fail "cannot create a folder.";
fail() {
  local message=$1;
  echo "Error: $message" >&2;
  exit 1;
}

# Function to find clang-tidy in its version. It sets TIDY_COMMAND.
#
# Usage:
#   find_tidy;
find_tidy() {
  local command='';
  local version='';
  for command in clang-tidy-21 clang-tidy; do
    version=$("$command" --version 2> /dev/null);
    if [[ "$version" == *"version $TIDY_VERSION."* ]]; then
      TIDY_COMMAND=$command;
      return 0;
    fi;
  done;
  fail "clang-tidy $TIDY_VERSION is not installed.";
}

# Function to leave out each folder of a path that is left again: a tool names a header with the
# folder of the file that includes it. It sets SHORT_PATH.
#
# Arguments:
#   $1 - The path.
#
# Usage:
#   shorten_path tests/more/../../include/reader.h;
shorten_path() {
  SHORT_PATH=$1;
  while [[ "$SHORT_PATH" =~ $PARENT_PATTERN ]]; do
    SHORT_PATH=${BASH_REMATCH[1]}${BASH_REMATCH[2]};
  done;
}

# Function to run a check for each file. What it prints for the first file is
# then in $RESULTS_PATH/0.txt, for the second one in 1.txt, and so on. The folder
# is removed when the script ends.
#
# Arguments:
#   $1    - The check, a function that gets the file. It ends with an error only
#           when it cannot do its work.
#   $2... - The files.
#
# Usage:
#   check_side_by_side check_file include/*.h src/*.c;
check_side_by_side() {
  local check=$1;
  shift 1;
  local files=("$@");
  local number=0;
  local failed_files=0;
  local running_files=0;
  local core_count=0;
  core_count=$(nproc);
  RESULTS_PATH=$(mktemp -d);
  if [ $? -ne 0 ]; then
    fail "cannot create a folder for the results.";
  fi;
  trap 'rm -rf "$RESULTS_PATH"' EXIT;

  # Start one more as soon as a core is free.
  for number in "${!files[@]}"; do
    if [ "$running_files" -ge "$core_count" ]; then
      wait -n || failed_files=$((failed_files + 1));
      running_files=$((running_files - 1));
    fi;
    "$check" "${files[number]}" > "$RESULTS_PATH/$number.txt" &
    running_files=$((running_files + 1));
  done;
  while [ "$running_files" -gt 0 ]; do
    wait -n || failed_files=$((failed_files + 1));
    running_files=$((running_files - 1));
  done;
  if [ "$failed_files" -gt 0 ]; then
    fail "$failed_files file(s) could not be checked.";
  fi;
  RESULT_COUNT=${#files[@]};
}

# Function to print what a check found, in the order of the files. It returns 1
# when there is something.
#
# Usage:
#   print_results || exit 1;
print_results() {
  local number=0;
  local status=0;
  for ((number = 0; number < RESULT_COUNT; number++)); do
    if [ -s "$RESULTS_PATH/$number.txt" ]; then
      cat "$RESULTS_PATH/$number.txt";
      status=1;
    fi;
  done;
  return "$status";
}
