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

# @file sources.sh
# @brief Lists the standards and papers that C code names, and its README doesn't.
#
# A reader should see at once whose rules a library follows. So each source that the
# code names has to stand in the README too, in the section "## Standards and
# papers", with a link in the same row, list item or paragraph. A source is one of:
#   RFC 5424                          also RFCs 5424, RFC5424 and an address that
#                                     ends with it: https://www.rfc-editor.org/rfc/rfc5424
#   FIPS 180-4                        also FIPS PUB 180-4
#   ISO 8601                          also ISO/IEC 8601-1:2019
#   https://arxiv.org/abs/1412.6980   also /pdf/, with or without a version, such as v9
#   https://doi.org/10.1000/182       also https://dx.doi.org/10.1000/182
#
# ISO/IEC 9899 is the C language itself, so it is left out. The code may say less than
# the README, such as ISO 8601 for ISO 8601-1, but not more. The script prints each
# source once, with the place where it stands first, and ends with 1 when there is
# one. It opens no link: a page of somebody else would make it fail on a bad day.
#
# @usage
#   sources.sh README.md include/*.h src/*.c
#
# Arguments:
#   $1    - The README.
#   $2... - The C files.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

# What the README looks like.
SECTION='## Standards and papers';
HEADING_PATTERN='^##?[[:blank:]]';
FENCE_PATTERN='^[[:blank:]]*(```|~~~)';
# A list item or a row of a table: what stands before it is over.
ITEM_PATTERN='^[[:blank:]]*([-*+]|[0-9]+[.)])[[:blank:]]|^[[:blank:]]*\|';
LINK_PATTERN='https?://';

# What a source looks like: its organization, and its number behind that.
ORGANIZATION='(RFCs?|FIPS( PUB)?|ISO(/[A-Z]+)*( T[RS])?)';
STANDARD_PATTERN="(^|[^A-Za-z0-9_])$ORGANIZATION[ -]*([0-9]+(-[0-9]+)?)([^A-Za-z0-9_]|\$)";
C_LANGUAGE_PATTERN='^ISO 9899(-|$)';
RFC_ADDRESS_PATTERN='https?://[A-Za-z0-9./_-]*/rfc([0-9]+)([^A-Za-z0-9_]|$)';
ARXIV_PATTERN='https?://(www\.)?arxiv\.org/(abs|pdf)/(([A-Za-z.-]+/)?[0-9]+(\.[0-9]+)?)';
DOI_PATTERN='https?://(dx\.)?doi\.org/(10\.[0-9.]+/[^][[:space:]"<>|]+)';

# A name that is cut at the end of its line, and the rest of it on the next line.
CUT_NAME_PATTERN="(^|[^A-Za-z0-9_])${ORGANIZATION}[[:space:]]*\$";
NAME_REST_PATTERN='^[[:space:]]*(\*|//)?[[:space:]]*(((PUB|T[RS])[[:space:]])?[^[:space:]]*)';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;

# Function to take the signs off the end of a DOI that belong to the text around it,
# such as a full stop or the bracket of a link. It gives the result in TRIMMED.
#
# Arguments:
#   $1 - The DOI.
#
# Usage:
#   trim_doi '10.1000/182).';
trim_doi() {
  local name=$1;
  local opening='';
  local closing='';
  local is_done=0;
  while [ "$is_done" -eq 0 ]; do
    opening=${name//[^(]/};
    closing=${name//[^)]/};
    if [[ "$name" == *[.,\;:\'\`*/] ]]; then
      name=${name%?};
    elif [[ "$name" == *')' && "${#closing}" -gt "${#opening}" ]]; then
      name=${name%?};
    else
      is_done=1;
    fi;
  done;
  TRIMMED=$name;
}

# Function to find the sources in a text. It gives them in FOUND_SOURCES, each
# written one way.
#
# Arguments:
#   $1 - The text.
#
# Usage:
#   find_sources ' * The levels of RFC 5424.';
find_sources() {
  local text=$1;
  local rest=$text;
  local name='';
  FOUND_SOURCES=();
  while [[ "$rest" =~ $STANDARD_PATTERN ]]; do
    rest=${rest#*"${BASH_REMATCH[0]}"};
    name="${BASH_REMATCH[2]:0:4}";
    # The first letters are enough: RFC, FIPS or ISO.
    name="${name%%[s /]*} ${BASH_REMATCH[6]}";
    if [[ ! "$name" =~ $C_LANGUAGE_PATTERN ]]; then
      FOUND_SOURCES+=("$name");
    fi;
  done;
  rest=$text;
  while [[ "$rest" =~ $RFC_ADDRESS_PATTERN ]]; do
    rest=${rest#*"${BASH_REMATCH[0]}"};
    FOUND_SOURCES+=("RFC ${BASH_REMATCH[1]}");
  done;
  rest=$text;
  while [[ "$rest" =~ $ARXIV_PATTERN ]]; do
    rest=${rest#*"${BASH_REMATCH[0]}"};
    FOUND_SOURCES+=("https://arxiv.org/abs/${BASH_REMATCH[3]}");
  done;
  rest=$text;
  while [[ "$rest" =~ $DOI_PATTERN ]]; do
    rest=${rest#*"${BASH_REMATCH[0]}"};
    trim_doi "${BASH_REMATCH[2]}";
    FOUND_SOURCES+=("https://doi.org/$TRIMMED");
  done;
}

# Function to remember the sources of a row, a list item or a paragraph of the
# section, and whether a link stands beside them.
#
# Arguments:
#   $1 - The text.
#
# Usage:
#   keep_sources '| [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424) | the levels |';
keep_sources() {
  local text=$1;
  local name='';
  find_sources "$text";
  for name in "${FOUND_SOURCES[@]}"; do
    # Capitals and small letters are the same in a DOI.
    name=${name,,};
    if [[ "$text" =~ $LINK_PATTERN ]]; then
      IS_LINKED[$name]=1;
    fi;
    IS_NAMED[$name]=1;
  done;
}

# Function to read the section of the README.
#
# Arguments:
#   $1 - The README.
#
# Usage:
#   read_section README.md;
read_section() {
  local file=$1;
  local line='';
  local text='';
  local is_inside=0;
  local is_code=0;
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'};
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      is_code=$((1 - is_code));
    elif [ "$is_code" -eq 0 ] && [[ "$line" =~ $HEADING_PATTERN ]]; then
      is_inside=0;
      if [[ "$line" =~ ^"$SECTION"[[:blank:]]*$ ]]; then
        is_inside=1;
        HAS_SECTION=1;
      fi;
    elif [ "$is_inside" -eq 1 ] && [ "$is_code" -eq 0 ]; then
      if [ -z "$line" ] || [[ "$line" =~ $ITEM_PATTERN ]]; then
        keep_sources "$text";
        text='';
      fi;
      text+=" $line";
    fi;
  done < "$file";
  keep_sources "$text";
}

# Function to tell whether a source is in a list: the same one, or a part of it.
#
# Arguments:
#   $1    - The source, in small letters.
#   $2... - The list.
#
# Usage:
#   is_in_list 'iso 8601' "${!IS_NAMED[@]}";
is_in_list() {
  local name=$1;
  shift 1;
  local listed_name='';
  for listed_name in "$@"; do
    if [ "$listed_name" = "$name" ]; then
      return 0;
    fi;
    if [[ "$name" != https:* && "$listed_name" == "$name-"* ]]; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to check a source of the code, unless it was checked before.
#
# Arguments:
#   $1 - The source.
#   $2 - Its place: the file and the line.
#
# Usage:
#   check_source 'RFC 5424' include/logger.h:43;
check_source() {
  local source_name=$1;
  local place=$2;
  local name=${source_name,,};
  if [ -n "${IS_CHECKED[$name]:-}" ]; then
    return;
  fi;
  IS_CHECKED[$name]=1;
  if is_in_list "$name" "${!IS_LINKED[@]}"; then
    return;
  fi;
  STATUS=1;
  if [ "$HAS_SECTION" -eq 0 ]; then
    echo "$place: $source_name stands here, and $README has no section \"$SECTION\": write one that names it with its link.";
  elif is_in_list "$name" "${!IS_NAMED[@]}"; then
    echo "$place: $source_name has no link in the section \"$SECTION\" of $README: write it beside the name.";
  else
    echo "$place: $source_name stands here, and not in the section \"$SECTION\" of $README: name it there with its link.";
  fi;
}

# Function to check each source that a C file names.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/logger.c;
check_file() {
  local file=$1;
  local lines=();
  local number=0;
  local text='';
  local next_line='';
  local source_name='';
  if [ ! -r "$file" ]; then
    fail "cannot read $file.";
  fi;
  mapfile -t lines < "$file";
  for number in "${!lines[@]}"; do
    text=${lines[number]%$'\r'};
    if [[ "$text" =~ $CUT_NAME_PATTERN ]]; then
      next_line=${lines[number + 1]:-};
      # It matches every line. What stands behind the name has a line of its own.
      [[ "$next_line" =~ $NAME_REST_PATTERN ]];
      text+=" ${BASH_REMATCH[2]}";
    fi;
    find_sources "$text";
    for source_name in "${FOUND_SOURCES[@]}"; do
      check_source "$source_name" "$file:$((number + 1))";
    done;
  done;
}

README=$1;
shift 1;
STATUS=0;
HAS_SECTION=0;
declare -A IS_NAMED=();
declare -A IS_LINKED=();
declare -A IS_CHECKED=();

if [ -f "$README" ]; then
  read_section "$README";
fi;
for file in "$@"; do
  check_file "$file";
done;
exit "$STATUS";
