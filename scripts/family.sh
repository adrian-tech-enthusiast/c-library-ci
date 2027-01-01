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

# @file family.sh
# @brief Builds the newest release of each library with the newest releases of its pins, and runs
#        its tests.
#
# A release is tested with the pins that it names. A program takes later ones: libword 2.3 in
# place of 2.1, because another library needs it. The same main version promises that this works,
# and the script looks whether it does. It fetches each library at its newest release, raises each
# pin to the newest release of the same main version, and runs the job unit-tests.
#
# When that fails, it raises the pins one after another, and names the first one that doesn't fit.
# A pin with a newer main version is no failure: the library takes it with its own next version,
# and until then the line says so.
#
# It prints a line for each library, and ends with 1 when one of them failed. On GitHub, the same
# lines stand on the page of the run.
#
# @usage
#   family.sh <file with a name on each line> [<library>...]
#
# Environment:
#   PINS_URL    where the libraries are; on GitHub by default
#   GH_TOKEN    a token that reads the private ones, when the file names one

script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/helper.sh" || exit 1;
NAME='family';
LIST_FILE=$1;
if [ ! -f "$LIST_FILE" ]; then
  fail "there is no file with the names of the libraries: \"$LIST_FILE\".";
fi;
shift;

WORK_PATH=$(mktemp -d);
if [ $? -ne 0 ]; then
  fail "cannot create a folder for the libraries.";
fi;
trap 'rm -rf "$WORK_PATH"' EXIT;
# The newest release of each library and main version, such as "libword v2", and of each library.
declare -A NEWEST_TAGS=();

# Function to print a line, also on the page of the run.
#
# Arguments:
#   $1 - The line.
#
# Usage:
#   say "libword v2.3.0: passes.";
say() {
  local line=$1;
  echo "$line";
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "- $line" >> "$GITHUB_STEP_SUMMARY";
  fi;
}

# Function to find the newest releases of a library, for NEWEST_TAGS. Each library is asked once.
#
# Arguments:
#   $1 - The library.
#
# Usage:
#   find_newest libword;
find_newest() {
  local library=$1;
  local tag='';
  if [ -n "${NEWEST_TAGS[$library]:-}" ]; then
    return;
  fi;
  try_again "cannot read the releases of $library" list_releases "$library";
  for tag in "${RELEASE_TAGS[@]}"; do
    NEWEST_TAGS[$library]=$tag;
    NEWEST_TAGS[$library ${tag%%.*}]=$tag;
  done;
}

# Function to find the pins of a library that have a newer release. It fills MOVED_PINS with lines
# "libword v2.1.0 v2.3.0", and NEXT_PINS with the releases of a newer main version.
#
# Arguments:
#   $1 - Path to the library's deps.txt.
#
# Usage:
#   find_moved_pins "$library_path/.github/deps.txt";
find_moved_pins() {
  local pins_file=$1;
  local pin_name='';
  local pin_tag='';
  local newest_tag='';
  MOVED_PINS=();
  NEXT_PINS=();
  if [ ! -f "$pins_file" ]; then
    return;
  fi;
  while read -r pin_name pin_tag _; do
    if [[ "$pin_name" == '#'* || ! "$pin_tag" =~ $RELEASE_PATTERN ]]; then
      continue;
    fi;
    find_newest "$pin_name";
    newest_tag=${NEWEST_TAGS[$pin_name ${pin_tag%%.*}]:-$pin_tag};
    if [ "$newest_tag" != "$pin_tag" ]; then
      MOVED_PINS+=("$pin_name $pin_tag $newest_tag");
    fi;
    if [ "${NEWEST_TAGS[$pin_name]:-$newest_tag}" != "$newest_tag" ]; then
      NEXT_PINS+=("$pin_name ${NEWEST_TAGS[$pin_name]}");
    fi;
  done < "$pins_file";
}

# Function to raise a pin to its newest release, also in the README: a check compares the versions
# that it names with those of deps.txt.
#
# Arguments:
#   $1 - Path to the library's folder.
#   $2 - The pin, as it stands in MOVED_PINS.
#
# Usage:
#   raise_pin "$library_path" 'libword v2.1.0 v2.3.0';
raise_pin() {
  local library_path=$1;
  local pin_name='';
  local old_tag='';
  local new_tag='';
  local old_version='';
  read -r pin_name old_tag new_tag <<< "$2";
  old_version=${old_tag#v};
  sed -i "s/^$pin_name $old_tag /$pin_name $new_tag /" "$library_path/.github/deps.txt";
  if [ -f "$library_path/README.md" ]; then
    # A point stands for any character in a pattern, so each one is a class of its own.
    sed -i -E "/\b$pin_name\b/s/\b(v?)${old_version//./[.]}\b/\1${new_tag#v}/g" "$library_path/README.md";
  fi;
}

# Function to build a library and to run its tests. The log stands beside its folder.
#
# Arguments:
#   $1 - Path to the library's folder.
#
# Usage:
#   if run_library "$library_path"; then
run_library() {
  local library_path=$1;
  (cd "$library_path" && .github/build.sh unit-tests) > "$library_path.log" 2>&1;
}

# Function to say why a library failed: with its own pins too, or from which raised pin on.
#
# Arguments:
#   $1 - The library and its tag, for the line.
#   $2 - Path to the library's folder. Every pin in it is raised.
#
# Usage:
#   explain_failure 'libcsv v5.0.0' "$library_path";
explain_failure() {
  local library=$1;
  local library_path=$2;
  local pin='';
  local pin_name='';
  local old_tag='';
  local new_tag='';
  tail -n 30 "$library_path.log";
  git -C "$library_path" checkout --quiet .;
  if ! run_library "$library_path"; then
    say "$library: FAILS, and with the pins of its release too.";
    return;
  fi;
  for pin in "${MOVED_PINS[@]}"; do
    raise_pin "$library_path" "$pin";
    if ! run_library "$library_path"; then
      read -r pin_name old_tag new_tag <<< "$pin";
      say "$library: FAILS with $pin_name $new_tag, and passes with $old_tag.";
      return;
    fi;
  done;
  say "$library: FAILED once, and passed with the same pins when it ran again.";
}

# Function to test the newest release of a library. It returns 1 when it failed.
#
# Arguments:
#   $1 - The library.
#
# Usage:
#   test_library libcsv;
test_library() {
  local library=$1;
  local library_path="$WORK_PATH/$1";
  local tag='';
  local pin='';
  local raised='';
  local behind='';
  find_newest "$library";
  tag=${NEWEST_TAGS[$library]:-};
  if [ -z "$tag" ]; then
    say "$library: has no release yet.";
    return 0;
  fi;
  try_again "cannot fetch $library $tag" fetch_pin "$library" "refs/tags/$tag" "$library_path";
  find_moved_pins "$library_path/.github/deps.txt";
  for pin in "${MOVED_PINS[@]}"; do
    raise_pin "$library_path" "$pin";
    raised+="${raised:+, }${pin%% *} ${pin##* }";
  done;
  for pin in "${NEXT_PINS[@]}"; do
    behind+="${behind:+, }$pin";
  done;
  if ! run_library "$library_path"; then
    explain_failure "$library $tag" "$library_path";
    return 1;
  fi;
  say "$library $tag: passes${raised:+, also with $raised}.${behind:+ It can take a new main version: $behind.}";
}

LIBRARIES=("$@");
if [ "${#LIBRARIES[@]}" -eq 0 ]; then
  while read -r library _; do
    if [[ -n "$library" && "$library" != '#'* ]]; then
      LIBRARIES+=("$library");
    fi;
  done < "$LIST_FILE";
fi;
failed_count=0;
for library in "${LIBRARIES[@]}"; do
  echo "==> $library";
  test_library "$library" || failed_count=$((failed_count + 1));
done;
if [ "$failed_count" -gt 0 ]; then
  fail "$failed_count of ${#LIBRARIES[@]} libraries failed. The lines above name them.";
fi;
