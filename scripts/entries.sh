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

# @file entries.sh
# @brief Checks that each entry of .github/coverage.txt still names a line of the code.
#
# An entry names a place by its file, its function and the text of its line. Who renames a variable
# in that line leaves an entry behind that names nothing. The coverage job finds it too, but it
# builds the library and runs all tests first. This question needs the text alone.
#
# Whether the tests run the place, the script can't say. That stays with coverage.sh.
#
# It prints each entry with what is missing, and ends with 1 when there is one. Without a list it
# has nothing to ask.
#
# @usage
#   cd <library folder> && entries.sh

# A letter is a byte, and the files have the same order on every machine.
export LC_ALL=C;

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/coverage_list.sh" || exit 1;

declare -A HAS_FUNCTION;   # 1 for each function of the files, such as src/example.c:example_add.
declare -A IS_OPEN;        # 1 for each file with a bracket without its partner.

# Function to print each line of each function of some files: the file, the function and the text,
# with a tab between them. A file with a bracket without its partner has one line without a function.
#
# It is a shell of its own, because code.sh has arrays with the names of those in coverage_list.sh.
#
# Arguments:
#   $@ - The files.
#
# Usage:
#   print_functions src/example.c include/example.h;
print_functions() (
  local file='';
  local number=0;
  local line=0;
  source "$scripts_path/code.sh" || exit 1;
  for file in "$@"; do
    read_file_lines "$file" || exit 1;
    find_code;
    if [ "$UNPAIRED_LINE" -gt 0 ]; then
      printf '%s\t\t\n' "$file";
      continue;
    fi;
    for number in "${!FUNCTION_NAMES[@]}"; do
      for ((line = CODE_LINES[FUNCTION_NAMES[number]]; line <= CODE_LINES[FUNCTION_ENDS[number]]; line++)); do
        printf '%s\t%s\t%s\n' "$file" "${CODE_TEXTS[FUNCTION_NAMES[number]]}" "${FILE_LINES[line - 1]}";
      done;
    done;
  done;
)

# Function to fill the arrays with the lines of code in the files that the list names.
#
# Usage:
#   list_named_files;
list_named_files() {
  local files=();
  local file='';
  local function_name='';
  local text='';
  while IFS= read -r file; do
    if [ -f "$file" ]; then
      files+=("$file");
    fi;
  done < <(sed -n 's/^[[:space:]]*\(.*\)$/\1/; s/ | .*//p' "$LIST_NAME" | sort -u);
  while IFS=$'\t' read -r file function_name text; do
    if [ -z "$function_name" ]; then
      IS_OPEN[$file]=1;
      continue;
    fi;
    trim text;
    HAS_FUNCTION[$file:$function_name]=1;
    FIRST_INDEXES[$file]=${FIRST_INDEXES[$file]:-${#CODE_FILES[@]}};
    CODE_FILES+=("$file");
    CODE_FUNCTIONS+=("$function_name");
    CODE_TEXTS+=("$text");
    END_INDEXES[$file]=${#CODE_FILES[@]};
  done < <(print_functions "${files[@]}");
}

# Function to print what is missing for an entry that names no line.
#
# Arguments:
#   $1 - The entry's index.
#
# Usage:
#   print_entry 2;
print_entry() {
  local index=$1;
  local file=${ENTRY_FILES[index]};
  local function_name=${ENTRY_FUNCTIONS[index]};
  local problem='';
  if [ -z "$file" ]; then
    problem="write the entry as $LINE_FORM";
  elif [ ! -f "$file" ]; then
    problem="there is no file $file. Name the one where the line stands now, or remove the entry";
  elif [ -z "${HAS_FUNCTION[$file:$function_name]:-}" ]; then
    problem="$file has no function $function_name(). Name the one where the line stands now, or remove the entry";
  else
    problem="$function_name() has no line with this text. Write the line as it is now, or remove the entry";
  fi;
  printf '%s\n' "$LIST_NAME:${ENTRY_NUMBERS[index]}: $problem: ${ENTRY_CONTENTS[index]}";
}

if [ ! -f "$LIST_NAME" ]; then
  exit 0;
fi;
STATUS=0;
list_named_files;
read_list "$LIST_NAME";
for entry_index in "${!ENTRY_NUMBERS[@]}"; do
  # statements.sh reports a bracket without its partner, and then nobody knows the functions.
  if [[ "${ENTRY_STATES[entry_index]}" == 'gone' && -z "${IS_OPEN[${ENTRY_FILES[entry_index]:--}]:-}" ]]; then
    print_entry "$entry_index";
    STATUS=1;
  fi;
done;
exit "$STATUS";
