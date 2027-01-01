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

# @file readme.sh
# @brief Lists what a README leaves out, and its lines that are too long.
#
# A reader who opens a library wants to know which file does what. So the section
# "## How it is built" names each source of src/, and none that isn't there. A library
# under the GPL or Apache-2.0 also says how somebody can contribute, in "## Contributing": both
# licenses say something about a contribution. license.sh looks at what stands there.
#
# A README that tells how to install the library from its clone names both steps. In a fresh
# clone nothing is built yet, so ".github/build.sh install" alone ends with an error. The steps
# stand in one sentence, which is the same in every library, or in blocks of code.
#
# A README that downloads a header downloads each one of include/. The steps write its address out,
# or a loop has the names. A header that they leave out stops the program that includes it, also
# through another header. A name that has no file ends the download with an error.
#
# A line of text has at most 100 characters, so that a change shows only what changed. A
# table, a block of code and a link that is longer on its own can't be split, so they
# are left out.
#
# Each block of code names its language, and an output is "text". So a reader and a program can
# tell an example from what it prints. The script prints each place, and ends with 1 when there
# is one.
#
# @usage
#   readme.sh README.md LICENSE src/*.c include/*.h
#
# Arguments:
#   $1    - The README.
#   $2    - The license.
#   $3... - The sources of src/ and the headers of include/. A library that has only headers names
#           no source.
#
# Environment:
#   LIBRARY_NAME - The library, as in the address of its headers. Without it, the headers in every
#                  address are its own.

# Each byte is a character. A character outside ASCII has more than one byte, and each
# byte behind its first one is one of these.
export LC_ALL=C;
MORE_BYTES=$'[\x80-\xBF]';

LIBRARY_NAME=${LIBRARY_NAME:-};

MAX_LINE_LENGTH=100;
DESIGN_SECTION='## How it is built';
CONTRIBUTING_SECTION='## Contributing';
# The licenses that say something about a contribution, by the first line of their text.
LICENSE_PATTERN='^[[:blank:]]*(GNU GENERAL PUBLIC LICENSE|Apache License)[[:blank:]]*$';
BUILD_SENTENCE='To build the library yourself, clone the repository, run `.github/build.sh`, and then `sudo .github/build.sh install`, which writes to `/usr/local`, or to the folder in `PREFIX`.';

# What the README looks like.
HEADING_PATTERN='^##?[[:blank:]]';
FENCE_PATTERN='^[[:blank:]]*(```|~~~)';
BARE_FENCE_PATTERN='^[[:blank:]]*(```|~~~)[[:blank:]]*$';
TABLE_PATTERN='^[[:blank:]]*\|';
LONELY_WORD_PATTERN='^[[:blank:]]*(([-*+]|[0-9]+[.)])[[:blank:]]+)?[^[:blank:]]+$';
SOURCE_PATTERN='([A-Za-z0-9_.-]+\.c)([^A-Za-z0-9_]|$)';
BUILD_PATTERN='^[[:blank:]]*\.github/build\.sh[[:blank:]]*(#.*)?$';
INSTALL_PATTERN='\.github/build\.sh install([^A-Za-z0-9_-]|$)';
# A header in the folder include/ of the library, at some version, and the rest of the line.
HEADER_PATTERN="raw\\.githubusercontent\\.com/[^/[:space:]]+/${LIBRARY_NAME:-[^/[:space:]]+}/[^[:space:]]*/include/([^[:space:]\"']+)(.*)\$";
TARGET_PATTERN="^[\"']?[[:blank:]]+(-o|--output)[[:blank:]]+[\"']?([^[:space:]\"']+)";
LOOP_PATTERN='(^|[[:blank:];])for[[:blank:]]+([A-Za-z_][A-Za-z0-9_]*)[[:blank:]]+in[[:blank:]]+([^;]*)';
VARIABLE_PATTERN='\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?';

# Function to print a problem of the README.
#
# Arguments:
#   $1 - Its place: the file, or the file and the line.
#   $2 - What to do there.
#
# Usage:
#   report README.md:12 'split the line.';
report() {
  local place=$1;
  local problem=$2;
  echo "$place: $problem";
  STATUS=1;
}

# Function to report a line of text that is too long.
#
# Arguments:
#   $1 - The line.
#   $2 - Its number.
#
# Usage:
#   check_length 'The library reads a file.' 12;
check_length() {
  local line=$1;
  local number=$2;
  local characters=${line//$MORE_BYTES/};
  if [[ "${#characters}" -le "$MAX_LINE_LENGTH" || "$line" =~ $TABLE_PATTERN || "$line" =~ $LONELY_WORD_PATTERN ]]; then
    return;
  fi;
  report "$README:$number" "split the line: it has ${#characters} characters, and $MAX_LINE_LENGTH are the limit.";
}

# Function to keep the sources that a line of the section names, with the line.
#
# Arguments:
#   $1 - The line.
#   $2 - Its number.
#
# Usage:
#   keep_sources '- `src/reader.c` reads a record.' 12;
keep_sources() {
  local rest=$1;
  local number=$2;
  while [[ "$rest" =~ $SOURCE_PATTERN ]]; do
    NAMED_SOURCES[${BASH_REMATCH[1]}]=$number;
    rest=${rest#*"${BASH_REMATCH[1]}"};
  done;
}

# Function to keep the text without its line breaks, and to remember where it names the install
# step.
#
# Arguments:
#   $1 - A line of text.
#   $2 - Its number.
#
# Usage:
#   keep_text 'run `.github/build.sh`, and then' 12;
keep_text() {
  local line=$1;
  local number=$2;
  local -a words=();
  read -r -a words <<< "$line";
  TEXT="$TEXT ${words[*]}";
  # The step can go on from the line before.
  if [[ -z "$INSTALL_LINE" && "$LAST_TEXT ${words[*]}" =~ $INSTALL_PATTERN ]]; then
    INSTALL_LINE=$number;
  fi;
  LAST_TEXT=${words[*]};
}

# Function to look for the two steps in a line of code. The first one counts when it stands
# before the install step, in the same section.
#
# Arguments:
#   $1 - The line.
#   $2 - Its number.
#
# Usage:
#   keep_code 'sudo .github/build.sh install' 12;
keep_code() {
  local line=$1;
  local number=$2;
  if [[ "$line" =~ $BUILD_PATTERN ]]; then
    IS_BUILT=1;
  fi;
  if [[ "$line" =~ $INSTALL_PATTERN ]]; then
    INSTALL_LINE=${INSTALL_LINE:-$number};
    HAS_BOTH_STEPS=$((HAS_BOTH_STEPS | IS_BUILT));
  fi;
}

# Function to keep the header in an address: each word of a loop makes one name of it.
#
# Arguments:
#   $1 - The header, such as json.h or $header.h.
#   $2 - The number of the line.
#
# Usage:
#   keep_header '$header.h' 12;
keep_header() {
  local header=$1;
  local number=$2;
  local word='';
  local -a words=();
  if [[ "$header" =~ $VARIABLE_PATTERN && -n "${LOOP_WORDS[${BASH_REMATCH[1]}]:-}" ]]; then
    read -r -a words <<< "${LOOP_WORDS[${BASH_REMATCH[1]}]}";
    for word in "${words[@]}"; do
      DOWNLOADED_HEADERS[${header/"${BASH_REMATCH[0]}"/$word}]=$number;
    done;
    return;
  fi;
  DOWNLOADED_HEADERS[$header]=$number;
}

# Function to keep the headers that a line of code downloads, and the words of a loop. A line that
# ends with a backslash goes on in the next one.
#
# Arguments:
#   $1 - The line.
#   $2 - Its number.
#
# Usage:
#   keep_downloads 'for header in json json_status_codes; do' 12;
keep_downloads() {
  local rest="$OPEN_LINE$1";
  local number=${OPEN_NUMBER:-$2};
  local header='';
  OPEN_LINE='';
  OPEN_NUMBER='';
  if [[ "$rest" == *\\ ]]; then
    OPEN_LINE=${rest%\\};
    OPEN_NUMBER=$number;
    return;
  fi;
  if [[ "$rest" =~ $LOOP_PATTERN ]]; then
    LOOP_WORDS[${BASH_REMATCH[2]}]=${BASH_REMATCH[3]};
  fi;
  while [[ "$rest" =~ $HEADER_PATTERN ]]; do
    header=${BASH_REMATCH[1]};
    rest=${BASH_REMATCH[2]};
    DOWNLOAD_LINE=${DOWNLOAD_LINE:-$number};
    keep_header "$header" "$number";
    if [[ "$rest" =~ $TARGET_PATTERN && "${BASH_REMATCH[2]##*/}" != "$header" ]]; then
      report "$README:$number" "save $header under its own name, and not as ${BASH_REMATCH[2]##*/}.";
    fi;
  done;
}

# Function to read the README: its long lines, its sections, the sources that the section about
# the design names, the headers that it downloads, and how to build the library.
#
# Usage:
#   read_readme;
read_readme() {
  local line='';
  local number=0;
  local section='';
  local is_code=0;
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1));
    line=${line%$'\r'};
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      is_code=$((1 - is_code));
      if [[ "$is_code" -eq 1 && "$line" =~ $BARE_FENCE_PATTERN ]]; then
        report "$README:$number" 'name the language of this block behind the ```, such as c or bash; an output is text.';
      fi;
      continue;
    fi;
    if [ "$is_code" -eq 0 ]; then
      check_length "$line" "$number";
      keep_text "$line" "$number";
      if [[ "$line" =~ $HEADING_PATTERN ]]; then
        section=$line;
        HAS_SECTION[$section]=1;
        IS_BUILT=0;
      fi;
    else
      keep_code "$line" "$number";
      keep_downloads "$line" "$number";
    fi;
    if [ "$section" = "$DESIGN_SECTION" ]; then
      keep_sources "$line" "$number";
    fi;
  done < "$README";
}

# Function to compare the sources that the section names with the ones that are there.
#
# Arguments:
#   $1... - The sources of src/.
#
# Usage:
#   check_design src/reader.c src/writer.c;
check_design() {
  local file='';
  local name='';
  local -A is_there=();
  if [ -z "${HAS_SECTION[$DESIGN_SECTION]:-}" ]; then
    report "$README" "write the section \"$DESIGN_SECTION\": the parts of the library, each with its files and one line about it, and the way of one call through them.";
    return;
  fi;
  for file in "$@"; do
    name=${file##*/};
    is_there[$name]=1;
    if [ -z "${NAMED_SOURCES[$name]:-}" ]; then
      report "$README" "name $file in the section \"$DESIGN_SECTION\", and say what it does.";
    fi;
  done;
  while IFS= read -r name; do
    if [[ -n "$name" && -z "${is_there[$name]:-}" ]]; then
      report "$README:${NAMED_SOURCES[$name]}" "leave $name out: src/ has no such file.";
    fi;
  done < <(printf '%s\n' "${!NAMED_SOURCES[@]}" | sort);
}

# Function to compare the headers that the README downloads with the ones that are there. A README
# that downloads none is left alone.
#
# Arguments:
#   $1... - The headers of include/.
#
# Usage:
#   check_downloads include/json.h include/json_status_codes.h;
check_downloads() {
  local file='';
  local header='';
  local -A is_there=();
  if [ -z "$DOWNLOAD_LINE" ]; then
    return;
  fi;
  for file in "$@"; do
    header=${file#include/};
    is_there[$header]=1;
    if [ -z "${DOWNLOADED_HEADERS[$header]:-}" ]; then
      report "$README:$DOWNLOAD_LINE" "download $file in these steps too: without it, no program compiles that includes it, also through another header.";
    fi;
  done;
  while IFS= read -r header; do
    if [ -z "${is_there[$header]:-}" ]; then
      report "$README:${DOWNLOADED_HEADERS[$header]}" "leave $header out of these steps: include/ has no such file, and the download ends with an error.";
    fi;
  done < <(printf '%s\n' "${!DOWNLOADED_HEADERS[@]}" | sort);
}

# Function to check that a README which names the install step names the build before it.
#
# Usage:
#   check_build_steps;
check_build_steps() {
  if [[ -z "$INSTALL_LINE" || "$HAS_BOTH_STEPS" -eq 1 || "$TEXT" == *"$BUILD_SENTENCE"* ]]; then
    return;
  fi;
  report "$README:$INSTALL_LINE" "tell both steps in these words: \"$BUILD_SENTENCE\" In a fresh clone nothing is built, so the second step alone ends with an error.";
}

README=$1;
LICENSE=$2;
shift 2;
STATUS=0;
declare -A HAS_SECTION=();
declare -A NAMED_SOURCES=();
declare -A LOOP_WORDS=();
declare -A DOWNLOADED_HEADERS=();
SOURCES=();
HEADERS=();
TEXT='';
LAST_TEXT='';
INSTALL_LINE='';
IS_BUILT=0;
HAS_BOTH_STEPS=0;
OPEN_LINE='';
OPEN_NUMBER='';
DOWNLOAD_LINE='';

for file in "$@"; do
  if [[ "$file" == include/* ]]; then
    HEADERS+=("$file");
  else
    SOURCES+=("$file");
  fi;
done;
if [ ! -r "$README" ]; then
  echo "Error: cannot read $README." >&2;
  exit 1;
fi;
read_readme;
check_build_steps;
check_downloads "${HEADERS[@]}";
if [ "${#SOURCES[@]}" -gt 0 ]; then
  check_design "${SOURCES[@]}";
fi;
if [[ -z "${HAS_SECTION[$CONTRIBUTING_SECTION]:-}" ]] && grep -qsE "$LICENSE_PATTERN" "$LICENSE"; then
  report "$README" "write the section \"$CONTRIBUTING_SECTION\": a contribution has to be under the license of the library too.";
fi;
exit "$STATUS";
