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
# @brief Lists what the README says wrongly about other libraries: one that a program needs too and
#   that it leaves out, and a version that isn't the right one.
#
# Whoever installs a library installs its requirements first, with the versions that the README
# names. The tests ran with the ones of deps.txt, so both have to be the same. A program needs a
# library when:
# - the shared library loads it, or another one that it loads does;
# - a public header includes its header, or another header that this one includes does.
#
# A library that is only compiled into this one is no requirement. For each requirement, one line
# of the README has a link to it and its version, and no other version. A pin of the branch next has
# no version yet: then any version on that line will do.
#
# A link to a release, such as [1.2.0](https://.../libstr/releases/tag/v1.2.0), names a version
# twice. Each of these links is looked at, also in the row of a library that only the build needs:
# - a version in its text is the one of its address;
# - when deps.txt has the library, it is the version of deps.txt.
#
# The script prints what is wrong, and ends with 1 when there is something. When it can't read one
# of its files, it says which one and ends with 2: then nobody knows what is wrong.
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
# The text of a link to a release, the address of its repository, and the release's version.
RELEASE_LINK_PATTERN="\[([^]]*)\]\(([^)]*)/releases/tag/v?($VERSION_PATTERN)[^)]*\)";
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

# Function to report a requirement, unless a line of the README has its link and its version. A line
# that it reports isn't looked at again.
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
  local wrong_number='';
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
      wrong_number=$number;
    fi;
  done < "$README";
  if [ "$version" = 'next' ]; then
    echo "$README: name $pin_name on a line with a link to it and a version: a program that uses this library needs it too.";
  elif [ -n "$wrong_number" ]; then
    IS_REPORTED[$wrong_number]=1;
    echo "$README:$wrong_number: write $version for $pin_name, and no other version on this line: $PINS_FILE names this one.";
  else
    echo "$README: name $pin_name on a line with a link to it and its version, $version: a program that uses this library needs it too.";
  fi;
  STATUS=1;
}

# Function to check a link to a release: its text, and the version of deps.txt.
#
# Arguments:
#   $1 - The number of its line in the README.
#   $2 - Its text. One without a version has nothing to compare.
#   $3 - The address of the repository.
#   $4 - The version of the release.
#
# Usage:
#   check_release_link 12 1.0.0 https://example.org/libword 1.0.0;
check_release_link() {
  local number=$1;
  local text=$2;
  local library_name=${3##*/};
  local version=$4;
  local pin_version=${PIN_VERSIONS[$library_name]:-};
  local text_versions='';
  text_versions=$(grep -oE "$VERSION_PATTERN" <<< "$text" | sort -u);
  if [[ -n "$text_versions" && "$text_versions" != "$version" ]]; then
    echo "$README:$number: the text of a link says ${text_versions//$'\n'/ and }, and the link goes to $version of $library_name: write one version in both.";
    STATUS=1;
  elif [[ "$pin_version" =~ ^$VERSION_PATTERN$ && "$version" != "$pin_version" ]]; then
    echo "$README:$number: write $pin_version for $library_name, and not $version: $PINS_FILE names this one.";
    STATUS=1;
  fi;
}

# Function to check each link of the README to a release.
#
# Usage:
#   check_release_links;
check_release_links() {
  local line='';
  local number=0;
  local link='';
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1));
    if [ -n "${IS_REPORTED[$number]:-}" ]; then
      continue;
    fi;
    while [[ "$line" =~ $RELEASE_LINK_PATTERN ]]; do
      link=${BASH_REMATCH[0]};
      check_release_link "$number" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}";
      line=${line#*"$link"};
    done;
  done < "$README";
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
declare -A IS_REPORTED=();    # The lines of the README that were reported, by number.
declare -A PIN_VERSIONS=();   # The version of each pin, by name.
for ((i = 0; i < ${#FILES[@]}; i++)); do
  keep_needed_files "${FILES[i]}";
done;
# A library that only the tests use lies in another folder, so nothing here needs it.
while read -r pin_name pin_tag rest || [ -n "$pin_name" ]; do
  if [[ -z "$pin_name" || "$pin_name" = '#'* ]]; then
    continue;
  fi;
  PIN_VERSIONS[$pin_name]=${pin_tag#v};
  if is_needed "$pin_name"; then
    check_requirement "$pin_name" "${pin_tag#v}";
  fi;
done < "$PINS_FILE";
check_release_links;
exit "$STATUS";
