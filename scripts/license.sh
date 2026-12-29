#!/bin/bash
#
# @file license.sh
# @brief Checks that a library under Apache-2.0 has its license, and names its author in every file.
#
# The license lets everybody use, change and pass on the library. In return, its notices have to
# stay, so they have to be there: in the file NOTICE, and in each file of code, because a single
# file can be copied too. A library with another license is left as it is. One that has a NOTICE
# and no LICENSE has lost it.
#
# - LICENSE is the text of https://www.apache.org/licenses/LICENSE-2.0.txt, byte for byte. A
#   changed text is another license, and no program would know it.
# - NOTICE has four lines: the library's name, the copyright, the author's page and the
#   library's page. Everybody who passes the library on carries it, so it holds nothing else.
# - The first comment of each file ends with the copyright of NOTICE and the short name of
#   the license.
# - The README says what the license allows, how to credit the library, and under which terms a
#   contribution comes in.
# - CITATION.cff has the same for a program that writes a list of references, and the version
#   that the README installs. So a forgotten version shows before the release, and not after it.
#
# The script prints each place, and ends with 1 when there is one.
#
# @usage
#   license.sh libexample README.md src/*.c .github/build.sh .github/workflows/*.yml
#
# Arguments:
#   $1    - The library's name.
#   $2    - The README.
#   $3... - The files that need the two lines. The other files stand in the folder that it runs in.
#
# Environment:
#   RELEASE_VERSION  the version of the release that gets its files now, such as 1.2.0; empty
#                    when there is none
#
# Copyright 2026 Adrián Morelos
# SPDX-License-Identifier: Apache-2.0

# Each byte is a character, so a name may have any letter.
export LC_ALL=C;

LICENSE_NAME='Apache-2.0';
LICENSE_ADDRESS='https://www.apache.org/licenses/LICENSE-2.0.txt';
# sha256sum of that text.
LICENSE_SHA256='cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30';
# What the text of the license has, also when somebody changed a part of it.
LICENSE_PATTERN='^[[:blank:]]*Apache License[[:blank:]]*$';
SPDX_LINE="SPDX-License-Identifier: $LICENSE_NAME";
COPYRIGHT_PATTERN='^Copyright ([0-9]{4}-)?[0-9]{4} [^[:blank:]].*$';
PAGE_PATTERN='^https://[^[:blank:]]+$';
VERSION_PATTERN=$'\nversion: ([0-9]+\\.[0-9]+\\.[0-9]+)\n';
# The line of the README's installation that names the version.
INSTALLED_PATTERN='^[[:blank:]]*VERSION=v([0-9]+\.[0-9]+\.[0-9]+)$';
NOTICE_LINE_COUNT=4;

# The parts of the README, and what each one has to hold.
HEADING_PATTERN='^##?[[:blank:]]';
FENCE_PATTERN='^[[:blank:]]*(```|~~~)';
CONTRIBUTING_SECTION='## Contributing';
LICENSE_SECTION='## License';

# Function to print a problem.
#
# Arguments:
#   $1 - Its place: the file, or the file and the line.
#   $2 - What to do there.
#
# Usage:
#   report NOTICE:2 'write the copyright.';
report() {
  local place=$1;
  local problem=$2;
  echo "$place: $problem";
  STATUS=1;
}

# Function to compare LICENSE with the text of the license.
#
# Usage:
#   check_license;
check_license() {
  local sum='';
  if [ ! -r LICENSE ]; then
    report LICENSE "take the text of $LICENSE_ADDRESS: there is a NOTICE, and no license.";
    return;
  fi;
  sum=$(sha256sum < LICENSE);
  if [ "${sum%% *}" != "$LICENSE_SHA256" ]; then
    report LICENSE "take the text of $LICENSE_ADDRESS as it is: this one differs.";
  fi;
}

# Function to check the four lines of NOTICE, and to keep the copyright and the library's page for
# the other files.
#
# Usage:
#   check_notice;
check_notice() {
  local -a lines=();
  if [ ! -r NOTICE ]; then
    report NOTICE "write the file: \"$NAME\", the copyright, the author's page and the library's page, a line for each.";
    return;
  fi;
  mapfile -t lines < NOTICE;
  if [ "${lines[0]:-}" != "$NAME" ]; then
    report NOTICE:1 "write the library's name, $NAME.";
  fi;
  if [[ "${lines[1]:-}" =~ $COPYRIGHT_PATTERN ]]; then
    COPYRIGHT_LINE=${lines[1]};
  else
    report NOTICE:2 'write the copyright, as in "Copyright 2026 Ada Lovelace".';
  fi;
  if ! [[ "${lines[2]:-}" =~ $PAGE_PATTERN ]]; then
    report NOTICE:3 "write the address of the author's page, which starts with https://.";
  fi;
  if [[ "${lines[3]:-}" =~ $PAGE_PATTERN && "${lines[3]}" == *[/#]"$NAME" ]]; then
    LIBRARY_PAGE=${lines[3]};
  else
    report NOTICE:4 "write the address of the library's page, which starts with https:// and ends with its name, $NAME.";
  fi;
  if [ "${#lines[@]}" -gt "$NOTICE_LINE_COUNT" ]; then
    report "NOTICE:$((NOTICE_LINE_COUNT + 1))" "leave out what follows the $NOTICE_LINE_COUNT lines: everybody who passes the library on has to carry it.";
  fi;
}

# Function to give the last two lines of the first comment of a file, without the signs of the
# comment. The comment of a C file begins in its first line. In a script or a workflow, it is
# all lines from the first one on that begin with a "#".
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   read_first_comment src/example.c;
#   echo "${LAST_LINES[@]}";
read_first_comment() {
  local file=$1;
  local line='';
  local start='#';
  local is_first=1;
  LAST_LINES=('' '');
  if [[ "$file" == *.[ch] ]]; then
    start=' *';
  fi;
  while IFS= read -r line || [ -n "$line" ]; do
    if [[ "$is_first" -eq 1 && "$start" == ' *' ]]; then
      is_first=0;
      if [[ "$line" != '/*'* || "$line" == *'*/'* ]]; then
        return;
      fi;
      continue;
    fi;
    if [[ "$line" == *'*/'* && "$start" == ' *' ]] || [[ "$line" != "$start"* ]]; then
      return;
    fi;
    line=${line#"$start"};
    LAST_LINES=("${LAST_LINES[1]}" "${line# }");
  done < "$file";
}

# Function to check that the first comment of each file ends with the two lines.
#
# Arguments:
#   $1... - The files.
#
# Usage:
#   check_files src/example.c .github/build.sh;
check_files() {
  local file='';
  for file in "$@"; do
    read_first_comment "$file";
    if [[ "${LAST_LINES[0]}" != "$COPYRIGHT_LINE" || "${LAST_LINES[1]}" != "$SPDX_LINE" ]]; then
      report "$file" "end the first comment with these two lines: \"$COPYRIGHT_LINE\" and \"$SPDX_LINE\".";
    fi;
  done;
}

# Function to check that a section of the README is there, and holds some texts.
#
# Arguments:
#   $1    - The heading of the section.
#   $2    - What the section says.
#   $3... - The texts.
#
# Usage:
#   check_section '## License' 'what the license allows' '[NOTICE](NOTICE)';
check_section() {
  local section=$1;
  local subject=$2;
  local text='';
  shift 2;
  if [ -z "${SECTIONS[$section]:-}" ]; then
    report "$README" "write the section \"$section\": $subject.";
    return;
  fi;
  for text in "$@"; do
    if [[ "${SECTIONS[$section]}" != *"$text"* ]]; then
      report "$README" "name $text in the section \"$section\": $subject.";
    fi;
  done;
}

# Function to check what the README says about the license, and to keep the version that it installs.
#
# Usage:
#   check_readme;
check_readme() {
  local line='';
  local section='';
  local is_code=0;
  while IFS= read -r line || [ -n "$line" ]; do
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      is_code=$((1 - is_code));
    fi;
    if [[ "$line" =~ $INSTALLED_PATTERN ]]; then
      INSTALLED_VERSION=${BASH_REMATCH[1]};
    fi;
    if [[ "$is_code" -eq 0 && "$line" =~ $HEADING_PATTERN ]]; then
      section=$line;
    fi;
    if [ -n "$section" ]; then
      SECTIONS[$section]="${SECTIONS[$section]:-}$line"$'\n';
    fi;
  done < "$README";
  # readme.sh asks for the section itself.
  if [ -n "${SECTIONS[$CONTRIBUTING_SECTION]:-}" ]; then
    check_section "$CONTRIBUTING_SECTION" "a contribution comes in under $LICENSE_NAME, as section 5 of the license says" "$LICENSE_NAME";
  fi;
  check_section "$LICENSE_SECTION" 'what somebody may do with the library, what has to stay, and how to credit it' '[Apache License 2.0](LICENSE)' '[NOTICE](NOTICE)' '[CITATION.cff](CITATION.cff)';
}

# Function to check CITATION.cff: the form 1.2.0 of https://citation-file-format.github.io.
#
# Usage:
#   check_citation;
check_citation() {
  local line='';
  local content='';
  local lines=('cff-version: 1.2.0' "title: $NAME" "license: $LICENSE_NAME");
  if [ ! -r CITATION.cff ]; then
    report CITATION.cff 'write the file: how to name the library in a list of references.';
    return;
  fi;
  content=$'\n'$(< CITATION.cff)$'\n';
  if [ -n "$LIBRARY_PAGE" ]; then
    lines+=("repository-code: $LIBRARY_PAGE");
  fi;
  for line in "${lines[@]}"; do
    if [[ "$content" != *$'\n'"$line"$'\n'* ]]; then
      report CITATION.cff "write the line \"$line\".";
    fi;
  done;
  if ! [[ "$content" =~ $VERSION_PATTERN ]]; then
    report CITATION.cff 'write the version of the next release, as in "version: 1.0.0".';
  elif [[ -n "$RELEASE_VERSION" && "${BASH_REMATCH[1]}" != "$RELEASE_VERSION" ]]; then
    report CITATION.cff "write the line \"version: $RELEASE_VERSION\", as this release has it, and not ${BASH_REMATCH[1]}.";
  elif [[ -n "$INSTALLED_VERSION" && "${BASH_REMATCH[1]}" != "$INSTALLED_VERSION" ]]; then
    report CITATION.cff "write the line \"version: $INSTALLED_VERSION\", as the README installs it, and not ${BASH_REMATCH[1]}.";
  fi;
  for line in message authors; do
    if [[ "$content" != *$'\n'"$line:"* ]]; then
      report CITATION.cff "write the part \"$line\".";
    fi;
  done;
}

NAME=$1;
README=$2;
shift 2;
RELEASE_VERSION=${RELEASE_VERSION:-};
STATUS=0;
COPYRIGHT_LINE='';
LIBRARY_PAGE='';
INSTALLED_VERSION='';
LAST_LINES=();
declare -A SECTIONS=();

if [[ -e LICENSE || ! -e NOTICE ]] && ! grep -qsE "$LICENSE_PATTERN" LICENSE; then
  exit 0;
fi;
check_license;
check_notice;
if [ -n "$COPYRIGHT_LINE" ]; then
  check_files "$@";
fi;
if [ -r "$README" ]; then
  check_readme;
fi;
check_citation;
exit "$STATUS";
