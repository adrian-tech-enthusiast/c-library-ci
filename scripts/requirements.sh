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

# @file requirements.sh
# @brief Lists the libraries that a program needs too, and whose version the README leaves out.
#
# Whoever installs a library installs its requirements first, with the versions that the README
# names. The tests ran with the ones of deps.txt, so both have to be the same. A program needs a
# library when:
# - the shared library loads it, or another one that it loads does;
# - a public header includes its header, or another header that this one includes does.
#
# A library that is only compiled into this one is no requirement. For each requirement, one line
# of the README has a link to it and its version, and no other version. A pin of the branch next has
# no version yet: then any version on that line will do. The script prints what is
# missing, and ends with 1 when there is something. When it can't read one of its files, it says
# which one and ends with 2: then nobody knows what is missing.
#
# @usage
#   requirements.sh README.md .github/deps.txt build/deps/unit-tests bin/libjson.so include/*.h
#
# Arguments:
#   $1    - The README.
#   $2    - The pins, .github/deps.txt.
#   $3    - The folder of the built pins, with lib/ and include/. It has src/ too, with a folder
#           for each pin; without it, nobody knows which pin a header belongs to, and only what
#           is loaded counts.
#   $4... - What a program takes from the library: the shared one, and the public headers.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

VERSION_PATTERN='[0-9]+\.[0-9]+\.[0-9]+';
INCLUDE_PATTERN='^[[:space:]]*#[[:space:]]*include[[:space:]]*[<"]([^>"]+)[>"]';
LOADED_PATTERN='\(NEEDED\).*\[(.*)\]';

# Function to end the script when it can't do its work.
#
# Arguments:
#   $1 - What it can't read.
#
# Usage:
#   stop README.md;
stop() {
  local name=$1;
  echo "requirements.sh: cannot read $name.";
  exit 2;
}

# Function to keep a file of the pins that a program needs, once. The files that it needs itself
# are looked for later, because it goes to the end of the list.
#
# Arguments:
#   $1 - The file. One that the pins don't have is a file of the system, or of the library.
#
# Usage:
#   keep_file "$PINS_PATH/include/word.h";
keep_file() {
  local file=$1;
  if [[ -f "$file" && -z "${IS_KEPT[$file]:-}" ]]; then
    IS_KEPT[$file]=1;
    FILES+=("$file");
  fi;
}

# Function to keep the files that a header or a shared library needs.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   keep_needed_files include/json.h;
keep_needed_files() {
  local file=$1;
  local dynamic_section='';
  local line='';
  if [[ ! -f "$file" || ! -r "$file" ]]; then
    stop "$file";
  fi;
  if [[ "$file" == *.h ]]; then
    while IFS= read -r line; do
      if [[ "$line" =~ $INCLUDE_PATTERN ]]; then
        keep_file "$PINS_PATH/include/${BASH_REMATCH[1]}";
      fi;
    done < "$file";
    return;
  fi;
  dynamic_section=$(readelf --dynamic --wide "$file");
  if [ $? -ne 0 ]; then
    stop "what $file loads";
  fi;
  while IFS= read -r line; do
    if [[ "$line" =~ $LOADED_PATTERN ]]; then
      # The file has its main version behind its name, as libstr.so.5. The link of the pin has none.
      keep_file "$PINS_PATH/lib/${BASH_REMATCH[1]%%.so*}.so";
    fi;
  done <<< "$dynamic_section";
}

# Function to tell whether a program needs a pin: its shared library, or one of its headers.
#
# Arguments:
#   $1 - The pin's name.
#
# Usage:
#   if is_needed libword; then
is_needed() {
  local pin_name=$1;
  local header='';
  if [ -n "${IS_KEPT[$PINS_PATH/lib/$pin_name.so]:-}" ]; then
    return 0;
  fi;
  for header in "$PINS_PATH/src/$pin_name/include"/*.h; do
    if [ -n "${IS_KEPT[$PINS_PATH/include/${header##*/}]:-}" ]; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to report a requirement, unless a line of the README has its link and its version.
#
# Arguments:
#   $1 - The pin's name.
#   $2 - Its version; "next" for the branch, which has none yet.
#
# Usage:
#   check_requirement libword 1.0.0;
check_requirement() {
  local pin_name=$1;
  local version=$2;
  local line='';
  local number=0;
  local versions='';
  local wrong_line='';
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1));
    if [[ ! "$line" =~ /$pin_name([^A-Za-z0-9_-]|$) ]]; then
      continue;
    fi;
    versions=$(grep -oE "$VERSION_PATTERN" <<< "$line" | sort -u);
    if [[ "$versions" = "$version" || ("$version" = 'next' && -n "$versions") ]]; then
      return;
    fi;
    if [ -n "$versions" ]; then
      wrong_line="$README:$number";
    fi;
  done < "$README";
  if [ "$version" = 'next' ]; then
    echo "$README: name $pin_name on a line with a link to it and a version: a program that uses this library needs it too.";
  elif [ -n "$wrong_line" ]; then
    echo "$wrong_line: write $version for $pin_name, and no other version on this line: $PINS_FILE names this one.";
  else
    echo "$README: name $pin_name on a line with a link to it and its version, $version: a program that uses this library needs it too.";
  fi;
  STATUS=1;
}

README=$1;
PINS_FILE=$2;
PINS_PATH=$3;
shift 3;
STATUS=0;
for file in "$README" "$PINS_FILE"; do
  if [[ ! -f "$file" || ! -r "$file" ]]; then
    stop "$file";
  fi;
done;
if [ ! -d "$PINS_PATH" ]; then
  stop "the folder of the built pins, $PINS_PATH";
fi;
FILES=("$@");
declare -A IS_KEPT=();
for ((i = 0; i < ${#FILES[@]}; i++)); do
  keep_needed_files "${FILES[i]}";
done;
# A library that only the tests use lies in another folder, so nothing here needs it.
while read -r pin_name pin_tag rest || [ -n "$pin_name" ]; do
  if [[ -n "$pin_name" && "$pin_name" != '#'* ]] && is_needed "$pin_name"; then
    check_requirement "$pin_name" "${pin_tag#v}";
  fi;
done < "$PINS_FILE";
exit "$STATUS";
