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

# @file release_files.sh
# @brief Checks that the README and UPGRADING.md name the files that a release gets.
#
# A shared library has its main version in the name of its file, such as libjson.so.5. The build
# takes it from CITATION.cff, and no compiler reads the README. So a README can install a file that
# no release has, and the first one who notices it is somebody who can't install the library.
#
# - A lib<name>.so.<number> in the README has the main version of the next release, in a command and
#   in a text.
# - A README with the section "## Installation" names each file that a release gets. When a release
#   gets its files now, every README does.
# - The first part of UPGRADING.md is about that main version too, as "## From version 4 to version
#   5", and so is the number of each lib<name>.so.<number> in this part. The parts behind it
#   are about older versions, and are left as they are.
#
# The script prints each place, and ends with 1 when there is one.
#
# @usage
#   release_files.sh libjson 5 README.md UPGRADING.md libjson.so.5 libjson.a
#
# Arguments:
#   $1    - The library's name.
#   $2    - The main version of the next release.
#   $3    - The README.
#   $4    - The file that says what a new main version changes. A library may have none.
#   $5... - The names of the files that a release gets.
#
# Environment:
#   RELEASE_VERSION  the version of the release that gets its files now, such as 1.2.0; empty
#                    when there is none

# Each byte is a character, so a text may have any letter.
export LC_ALL=C;

INSTALLATION_PATTERN='^## Installation[[:blank:]]*$';
HEADING_PATTERN='^##[[:blank:]]';
FENCE_PATTERN='^[[:blank:]]*(```|~~~)';

# Function to print a problem.
#
# Arguments:
#   $1 - Its place: the file, or the file and the line.
#   $2 - What to do there.
#
# Usage:
#   report README.md:12 'write libjson.so.5, and not libjson.so.4.';
report() {
  local place=$1;
  local problem=$2;
  echo "$place: $problem";
  STATUS=1;
}

# Function to check the number of each shared library of this name in a line. The name without a
# number is the link that the build of a program takes, so it is right everywhere.
#
# Arguments:
#   $1 - The place of the line, such as README.md:12.
#   $2 - The line.
#
# Usage:
#   check_numbers README.md:12 "$line";
check_numbers() {
  local place=$1;
  local rest=$2;
  local file_name='';
  local number='';
  while [[ "$rest" =~ $SHARED_FILE_PATTERN ]]; do
    file_name=${BASH_REMATCH[2]};
    number=${BASH_REMATCH[4]};
    rest=${BASH_REMATCH[6]};
    if [ "$number" != "$MAIN_VERSION" ]; then
      report "$place" "write $file_name.so.$MAIN_VERSION, and not $file_name.so.$number: CITATION.cff has the main version $MAIN_VERSION, and the build makes this file.";
    fi;
  done;
}

# Function to check the README: the numbers, and that each file of a release has its name there.
#
# Arguments:
#   $@ - The names of the files.
#
# Usage:
#   check_readme libjson.so.5 libjson.a;
check_readme() {
  local line='';
  local number=0;
  local is_code=0;
  local is_installed=0;
  local readme_text='';
  local file_name='';
  local name_pattern='';
  if [ -r "$README" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      number=$((number + 1));
      readme_text+="$line"$'\n';
      if [[ "$line" =~ $FENCE_PATTERN ]]; then
        is_code=$((1 - is_code));
      elif [[ "$is_code" -eq 0 && "$line" =~ $INSTALLATION_PATTERN ]]; then
        is_installed=1;
      fi;
      check_numbers "$README:$number" "$line";
    done < "$README";
  fi;
  if [[ "$is_installed" -eq 0 && -z "$RELEASE_VERSION" ]]; then
    return;
  fi;
  for file_name in "$@"; do
    # A point behind the name can end a sentence, and with a letter or a digit it is another name.
    name_pattern="(^|[^A-Za-z0-9_])${file_name//./\\.}([^A-Za-z0-9_.]|\\.[^A-Za-z0-9_])";
    if [[ ! "$readme_text" =~ $name_pattern ]]; then
      report "$README" "name $file_name: a release gets this file, and without its name nobody installs it.";
    fi;
  done;
}

# Function to check the first part of UPGRADING.md, which is about the newest main version.
#
# Usage:
#   check_upgrading;
check_upgrading() {
  local line='';
  local number=0;
  local is_code=0;
  local part_count=0;
  local wanted="begin with what the newest main version changes, under the heading \"## From version $((MAIN_VERSION - 1)) to version $MAIN_VERSION\".";
  local heading_pattern="^## From version [0-9]+ to version $MAIN_VERSION[[:blank:]]*\$";
  if [ ! -r "$UPGRADING" ]; then
    return;
  fi;
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1));
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      is_code=$((1 - is_code));
    elif [[ "$is_code" -eq 0 && "$line" =~ $HEADING_PATTERN ]]; then
      part_count=$((part_count + 1));
      if [ "$part_count" -eq 2 ]; then
        return;
      fi;
      if [[ ! "$line" =~ $heading_pattern ]]; then
        report "$UPGRADING:$number" "$wanted";
        return;
      fi;
    fi;
    check_numbers "$UPGRADING:$number" "$line";
  done < "$UPGRADING";
  if [ "$part_count" -eq 0 ]; then
    report "$UPGRADING" "$wanted";
  fi;
}

NAME=$1;
MAIN_VERSION=$2;
README=$3;
UPGRADING=$4;
shift 4;
RELEASE_VERSION=${RELEASE_VERSION:-};
STATUS=0;
# A name of this library, and the number behind it: libjson.so.5, libjson_test.so.5 or
# libjson.so.5.1.0. Another library's name can end in the same letters.
SHARED_FILE_PATTERN="(^|[^A-Za-z0-9_])($NAME(_test)?)\\.so\\.([0-9]+(\\.[0-9]+)*)(.*)\$";

check_readme "$@";
check_upgrading;
exit "$STATUS";
