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
# - Each file starts with a box that has the copyright and the author's page of NOTICE, where the
#   license stands, and its short name. An empty line stands under it.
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
#   $3... - The files that need the box. The other files stand in the folder that it runs in.
#
# Environment:
#   RELEASE_VERSION  the version of the release that gets its files now, such as 1.2.0; empty
#                    when there is none

# Each byte is a character, so a name may have any letter.
export LC_ALL=C;

LICENSE_NAME='Apache-2.0';
LICENSE_ADDRESS='https://www.apache.org/licenses/LICENSE-2.0.txt';
# sha256sum of that text.
LICENSE_SHA256='cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30';
# What the text of the license has, also when somebody changed a part of it.
LICENSE_PATTERN='^[[:blank:]]*Apache License[[:blank:]]*$';
COPYRIGHT_PATTERN='^Copyright ([0-9]{4}-)?[0-9]{4} ([^[:blank:]].*)$';
PAGE_PATTERN='^https://[^[:blank:]]+$';
VERSION_PATTERN=$'\nversion: ([0-9]+\\.[0-9]+\\.[0-9]+)\n';
# The line of the README's installation that names the version.
# A line of the README that downloads a shared library from a release. It gives the library's name.
DOWNLOAD_PATTERN='/releases/download/[^[:space:]]*/(lib[a-z0-9_]+)\.so';
INSTALLED_PATTERN='^[[:blank:]]*VERSION=v([0-9]+\.[0-9]+\.[0-9]+)$';
NOTICE_LINE_COUNT=4;

# The box: the letters between "| " and "|", the line that has the license's short name, and a border.
ROW_LENGTH=69;
SPDX_TAG='SPDX-License-Identifier:';
BOX_PATTERN="^(  |# )\\| $SPDX_TAG";
BORDER_PATTERN='^(  |# )\+-';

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

# Function to check the four lines of NOTICE, and to keep the copyright, the author and the two
# pages for the other files.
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
    AUTHOR=${BASH_REMATCH[2]};
  else
    report NOTICE:2 'write the copyright, as in "Copyright 2026 Ada Lovelace".';
  fi;
  if [[ "${lines[2]:-}" =~ $PAGE_PATTERN ]]; then
    AUTHOR_PAGE=${lines[2]};
  else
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

# Function to put a text between the two sides of the box. A letter with an accent has more than
# one byte, and it counts once.
#
# Arguments:
#   $1 - The text.
#
# Usage:
#   add_row 'Copyright 2026 Ada Lovelace';
add_row() {
  local text=$1;
  local letters=${text//[$'\x80'-$'\xBF']/};
  local padding='';
  if [ "${#letters}" -lt "$ROW_LENGTH" ]; then
    printf -v padding '%*s' "$((ROW_LENGTH - ${#letters}))" '';
  fi;
  BOX+=("| $text$padding|");
}

# Function to build the box that each file starts with, from the copyright and the author's page
# of NOTICE. It has the form of the one in the sources of PHP.
#
# Usage:
#   build_box;
build_box() {
  local border='';
  printf -v border '%*s' "$((ROW_LENGTH + 1))" '';
  border="+${border// /-}+";
  BOX=("$border");
  add_row "$COPYRIGHT_LINE";
  BOX+=("$border");
  add_row 'This source file is subject to the Apache License 2.0 that is';
  add_row 'bundled with this package in the file LICENSE, and is available';
  add_row 'through the World Wide Web at';
  add_row '<https://www.apache.org/licenses/LICENSE-2.0>.';
  add_row '';
  add_row "$SPDX_TAG $LICENSE_NAME";
  BOX+=("$border");
  add_row "Author: $AUTHOR <$AUTHOR_PAGE>";
  BOX+=("$border");
}

# Function to check that a file starts with the box, has it once, and an empty line under it.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/example.c;
check_file() {
  local file=$1;
  local index=0;
  local start=0;
  local is_at_start=0;
  local lines=();
  local expected=("${BOX[@]/#/# }");
  local places=();
  mapfile -t lines < "$file";
  if [[ "$file" == *.[ch] ]]; then
    expected=('/*' "${BOX[@]/#/  }" '*/');
    start=1;
  elif [[ "${lines[0]:-}" == '#!'* ]]; then
    expected=("${lines[0]}" '#' "${expected[@]}");
    start=2;
  fi;

  # The line with the short name of the license tells where a box is.
  for index in "${!lines[@]}"; do
    if [[ "${lines[index]}" =~ $BOX_PATTERN ]]; then
      places+=("$((index + 1))");
    fi;
  done;
  if [ "${#places[@]}" -eq 0 ]; then
    report "$file" "start the file with the box of the license: it names the author, and says where the license stands.";
    return;
  fi;
  for ((index = 0; index <= start; index++)); do
    if [[ "${lines[index]:-}" =~ $BORDER_PATTERN ]]; then
      is_at_start=1;
    fi;
  done;
  if [ "$is_at_start" -eq 0 ]; then
    report "$file:${places[0]}" 'move this box to the start of the file.';
    return;
  fi;
  for index in "${!expected[@]}"; do
    if [ "${lines[index]:-}" != "${expected[index]}" ]; then
      report "$file:$((index + 1))" "write this line of the box as \"${expected[index]}\".";
      return;
    fi;
  done;
  index=${#expected[@]};
  if [[ -n "${lines[index]:-}" || -z "${lines[index + 1]:-}" ]]; then
    report "$file:$((index + 1))" 'leave one empty line under the box.';
  fi;
  if [ "${#places[@]}" -gt 1 ]; then
    report "$file:${places[1]}" 'leave out this box: the file starts with one.';
  fi;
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

# Function to tell whether a line names a shared library only with one ending, such as .so.5.
#
# Arguments:
#   $1 - The line.
#   $2 - The library's name.
#   $3 - The ending.
#
# Usage:
#   if names_only "$line" libjson .so.5; then
names_only() {
  local rest=$1;
  local name_pattern="$2(\\.so[.0-9]*)(.*)\$";
  while [[ "$rest" =~ $name_pattern ]]; do
    if [ "${BASH_REMATCH[1]}" != "$3" ]; then
      return 1;
    fi;
    rest=${BASH_REMATCH[2]};
  done;
}

# Function to check the lines of the README that download a shared library from a release. The
# file there has the main version behind its name, as libjson.so.5, and a release can hold no
# link. So the README names that file, and makes the link that the build of a program takes.
#
# Usage:
#   check_downloads;
check_downloads() {
  local suffix=".so.${INSTALLED_VERSION%%.*}";
  local name='';
  local link='';
  local link_pattern='';
  local index=0;
  if [ -z "$INSTALLED_VERSION" ]; then
    return;
  fi;
  for index in "${!DOWNLOAD_LINES[@]}"; do
    name=${DOWNLOADED_NAMES[index]};
    link="sudo ln -sf $name$suffix /usr/local/lib/$name.so";
    # The link has the plain name of the same library, in whatever folder, and ends its line.
    link_pattern="ln -sf $name${suffix//./\\.} ([^[:space:]]*/)?$name\\.so"$'\n';
    if ! names_only "${DOWNLOAD_TEXTS[index]}" "$name" "$suffix"; then
      report "$README:${DOWNLOAD_LINES[index]}" "the release has the file $name$suffix: download that one, under that name, and make the link for the build of a program: \"$link\".";
    elif [[ ! "$README_TEXT" =~ $link_pattern ]]; then
      report "$README:${DOWNLOAD_LINES[index]}" "make the link for the build of a program behind the download: \"$link\".";
    fi;
  done;
}

# Function to check what the README says about the license, and to keep the version that it installs
# and the lines that download a shared library.
#
# Usage:
#   check_readme;
check_readme() {
  local line='';
  local section='';
  local is_code=0;
  local number=0;
  while IFS= read -r line || [ -n "$line" ]; do
    number=$((number + 1));
    README_TEXT+="$line"$'\n';
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      is_code=$((1 - is_code));
    fi;
    if [[ "$line" =~ $INSTALLED_PATTERN ]]; then
      INSTALLED_VERSION=${BASH_REMATCH[1]};
    fi;
    if [[ "$line" =~ $DOWNLOAD_PATTERN ]]; then
      DOWNLOAD_LINES+=("$number");
      DOWNLOAD_TEXTS+=("$line");
      DOWNLOADED_NAMES+=("${BASH_REMATCH[1]}");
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
  check_downloads;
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
AUTHOR='';
AUTHOR_PAGE='';
LIBRARY_PAGE='';
INSTALLED_VERSION='';
README_TEXT='';
DOWNLOAD_LINES=();
DOWNLOAD_TEXTS=();
DOWNLOADED_NAMES=();
BOX=();
declare -A SECTIONS=();

if [[ -e LICENSE || ! -e NOTICE ]] && ! grep -qsE "$LICENSE_PATTERN" LICENSE; then
  exit 0;
fi;
check_license;
check_notice;
if [[ -n "$COPYRIGHT_LINE" && -n "$AUTHOR_PAGE" ]]; then
  build_box;
  for file in "$@"; do
    check_file "$file";
  done;
fi;
if [ -r "$README" ]; then
  check_readme;
fi;
check_citation;
exit "$STATUS";
