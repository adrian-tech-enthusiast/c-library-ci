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

# @file arguments.sh
# @brief Lists the arguments of public functions that a program can write in the wrong order,
#   while the compiler says nothing.
#
# copy(from, to) and copy(to, from) both compile when the two have types that C takes for each
# other: two texts, an int and a size_t, a pointer and the same one with a const. That is no
# mistake in itself, because most functions need two numbers somewhere. The list shows where a
# wrong call is silent, so that somebody can ask whether a test, a refusal or a struct with names
# would find it.
#
# clang-tidy finds them, with its check bugprone-easily-swappable-parameters.
#
# @usage
#   arguments.sh <files> -- <flags>
#
# Arguments:
#   files    the headers of include/ and the sources of src/, from the library's folder, which
#            is the current one. A function is public when one of these headers declares it
#   flags    the compiler's flags that say how to read a file
#
# It ends with 1 only when it can't do its work.

# Each byte is a character.
export LC_ALL=C;

CHECK='bugprone-easily-swappable-parameters';
# Two are enough, an int counts as a size_t, and a pointer as one to a const. The check leaves
# out some names and some pairs by itself, and nothing is left out here.
OPTIONS="$CHECK.MinimumLength: 2, $CHECK.ModelImplicitConversions: true, $CHECK.QualifiersMix: true, $CHECK.SuppressParametersUsedTogether: false, $CHECK.IgnoredParameterNames: '', $CHECK.IgnoredParameterTypeSuffixes: ''";
# What clang-tidy says: the place and the function, and then a note for the first and for the
# last of the arguments.
PLACE_PATTERN="^(.+):([0-9]+):[0-9]+: warning: [0-9]+ adjacent parameters of '([A-Za-z_0-9]+)' ";
FIRST_PATTERN="note: the first parameter in the range is '(.*)'";
LAST_PATTERN="note: the last parameter in the range is '(.*)'";

script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/side_by_side.sh" || exit 1;

FILES=();
PUBLIC_HEADERS=();
while [ $# -gt 0 ] && [ "$1" != '--' ]; do
  FILES+=("$1");
  if [[ "$1" == include/* ]]; then
    PUBLIC_HEADERS+=("$1");
  fi;
  shift;
done;
shift;
TIDY_FLAGS=("$@");

# Function to tell whether a header of include/ declares a function.
#
# Arguments:
#   $1 - The name of the function.
#
# Usage:
#   if is_public json_find; then
is_public() {
  local name=$1;
  [[ "$name" != *_internal_* ]] && grep -qE "(^|[^A-Za-z0-9_])$name\(" "${PUBLIC_HEADERS[@]}";
}

# Function to print the arguments of one file's functions that can change places.
#
# Arguments:
#   $1 - The file.
#
# Returns:
#   1 when clang-tidy can't read the file.
#
# Usage:
#   list_arguments src/paths.c;
list_arguments() {
  local file=$1;
  local output='';
  local line='';
  local place='';
  local name='';
  local first='';
  output=$("$TIDY_COMMAND" --quiet --checks="-*,$CHECK" --config="{CheckOptions: {$OPTIONS}}" "$file" -- -x c "${TIDY_FLAGS[@]}" 2>&1);
  if [ $? -ne 0 ]; then
    echo "$output" >&2;
    return 1;
  fi;
  while IFS= read -r line; do
    if [[ "$line" =~ $PLACE_PATTERN ]]; then
      place="$file:${BASH_REMATCH[2]}";
      name=${BASH_REMATCH[3]};
    elif [[ "$line" =~ $FIRST_PATTERN ]]; then
      first=${BASH_REMATCH[1]};
    elif [[ "$line" =~ $LAST_PATTERN ]] && is_public "$name"; then
      echo "$place: $name(): $first ... ${BASH_REMATCH[1]}";
    fi;
  done <<< "$output";
}

find_tidy;
check_side_by_side list_arguments "${FILES[@]}";
print_results || exit 0;
