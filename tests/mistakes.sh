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

# @file mistakes.sh
# @brief Checks what the jobs say about each mistake in tests/data/mistakes/.
#
# Each file there holds one mistake, but for clean.c, clean.md, change.c and example.h.
# A .md file is a README, and its mistake stands in an example. Each folder in license/ is a library
# whose license or author is missing somewhere: it has the file with the mistake, and gets the others
# from license/clean/.
# mistakes.txt says what is wrong, who finds it, and a part of the message; or
# why nobody does. This script lets the scripts, the compiler, the analyzer, the
# sanitizers and Valgrind look at every file, and compares. A mistake that is no
# longer found fails, and one that is found now too, until its line says so.
#
# @usage
#   tests/mistakes.sh            # prints each difference and the count
#   tests/mistakes.sh messages   # prints every message: file | who | message

# Each byte is a character.
export LC_ALL=C;

ACTION=${1:-compare};
script_path=$(readlink -f "$0");
tests_path=$(dirname "$script_path");
REPOSITORY_PATH=$(dirname "$tests_path");
SCRIPTS_PATH="$REPOSITORY_PATH/scripts";
MISTAKES_PATH="$tests_path/data/mistakes";
MARCH=x86-64-v2;
# The first line of what Valgrind says about a mistake.
VALGRIND_PATTERN='^==[0-9]+== (Invalid|Conditional jump|Use of uninit|Source and|Process terminating|.* definitely lost)';
# The exit code of a program that clang's check stops: 128, and 4 for SIGILL.
STOPPED_BY_CLANG=132;
# What a file can get without a word about its mistake: the function belongs to
# another library, nothing in this one file uses it, its header stands in src/ here, or
# another mistake has the same pointer to a function.
OTHER_MESSAGE_PATTERN=' has one place: |defined but not used|macro .* is not used|is shared by the files of src/|has the same pointer to a function as';

# The mistakes are the sources of a library, so the jobs' own functions work.
PROJECT_PATH=$(mktemp -d);
if [ $? -ne 0 ]; then
  echo "Error: cannot create a folder for the mistakes." >&2;
  exit 1;
fi;
trap 'rm -rf "$PROJECT_PATH"' EXIT;
JOB='unit-tests';
source "$SCRIPTS_PATH/helper.sh" || exit 1;
source "$SCRIPTS_PATH/side_by_side.sh" || exit 1;

# Function to copy a mistake into the library. Each C file of a library starts with a
# block that says what it is, so the copy gets one, unless the mistake is about it.
#
# Arguments:
#   $1 - The name of the file in tests/data/mistakes/.
#
# Usage:
#   copy_mistake octal.c;
copy_mistake() {
  local file=$1;
  local copy=${file//-/_};
  {
    if [[ "$file" == *.[ch] ]] && ! grep -q '@file' "$MISTAKES_PATH/$file"; then
      printf '%s\n' '/**' " * @file $copy" ' * @brief Hold one planted mistake.' ' */' '';
    fi;
    cat "$MISTAKES_PATH/$file";
  } > "$PROJECT_PATH/src/$copy";
}

# Function to print the messages of a compiler or a script about one file.
#
# Arguments:
#   $1 - The job or the script.
#
# Usage:
#   gcc ... 2>&1 | print_messages gcc;
print_messages() {
  local job=$1;
  local line='';
  while IFS= read -r line; do
    if [[ "$line" =~ ^([^ :]*/)?(src|include)/([^:/]+):[0-9]+(:[0-9]+)?:\ (.*)$ && "${BASH_REMATCH[5]}" != 'note: '* ]]; then
      echo "${BASH_REMATCH[3]} | $job | ${BASH_REMATCH[5]}";
    fi;
  done;
}

# Function to build the libraries of mistakes/license/, and to print what license.sh says about each
# one, as for the release 1.0.0.
#
# Usage:
#   check_licenses;
check_licenses() {
  local folder='';
  local name='';
  local line='';
  for folder in "$MISTAKES_PATH"/license/*; do
    name="license/${folder##*/}";
    name=${name//-/_};
    mkdir -p "$PROJECT_PATH/src/$name" && cd "$PROJECT_PATH/src/$name" && cp "$REPOSITORY_PATH/LICENSE" . && cp -r "$MISTAKES_PATH/license/clean/." . && cp -r "$folder/." . || exit 1;
    while IFS= read -r line; do
      if [[ "$line" =~ ^([^:]+)(:[0-9]+)?:\ (.*)$ ]]; then
        echo "$name/${BASH_REMATCH[1]} | license.sh | ${BASH_REMATCH[3]}";
      fi;
    done < <(RELEASE_VERSION='1.0.0' "$SCRIPTS_PATH/license.sh" libexample README.md src/example.c include/example.h .github/build.sh .github/workflows/release.yml 2>&1);
  done;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to compile a file as the jobs do, and to print the messages.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   compile_mistake src/octal.c;
compile_mistake() {
  local file=$1;
  local folder="$PROJECT_PATH/build/${file##*/}";
  local source="$PROJECT_PATH/$file";
  local level='';
  mkdir -p "$folder";
  cd "$folder" || return 1;

  # The jobs see a header only through a source that includes it.
  if [[ "$file" == *.h ]]; then
    source="$folder/includes.c";
    echo "#include \"$PROJECT_PATH/$file\"" > "$source";
  fi;
  "$COMPILER" "${WARNING_FLAGS[@]}" -c -o compiled.o "$source" 2>&1 | print_messages gcc;
  for level in $ANALYZER_LEVEL; do
    "$COMPILER" "${ANALYZER_JOB_FLAGS[@]}" "$level" -c -o analyzed.o "$source" 2>&1 | grep -v 'analyzer-too-complex' | print_messages analyzer;
  done;
}

# Function to call a mistake, and to print what the sanitizers, clang's check and Valgrind say.
#
# Arguments:
#   $1 - The number of its line in the list.
#
# Usage:
#   run_mistake 12;
run_mistake() {
  local number=$1;
  local output='';
  local line='';
  local app="$PROJECT_PATH/build/calls";
  output=$(valgrind "${VALGRIND_FLAGS[@]}" "$app-plain.app" "$number" 2>&1);
  while IFS= read -r line; do
    if [[ "$line" =~ $VALGRIND_PATTERN ]]; then
      echo "${FILES[number]} | valgrind | ${line#==*== }";
    fi;
  done <<< "$output";
  output=$(ASAN_OPTIONS="$SANITIZER_OPTIONS" "$app-sanitizers.app" "$number" 2>&1);
  while IFS= read -r line; do
    if [[ "$line" == *'runtime error: '* ]]; then
      echo "${FILES[number]} | sanitizers | ${line#*runtime error: }";
    elif [[ "$line" == *'ERROR: '*'Sanitizer: '* ]]; then
      echo "${FILES[number]} | sanitizers | ${line#*Sanitizer: }";
    fi;
  done <<< "$output";
  # clang's check says nothing: it ends the program with an instruction that no CPU has.
  output=$("$app-clang.app" "$number" 2>&1);
  if [ $? -eq "$STOPPED_BY_CLANG" ]; then
    echo "${FILES[number]} | clang | the program stops";
  fi;
}

# Function to build three programs that can make each call of the list: one with gcc's
# sanitizers, one with clang's check for undefined behavior, and one for Valgrind.
#
# Usage:
#   build_calls;
build_calls() {
  local number=0;
  local sources=("$PROJECT_PATH/src/change.c");
  local name='';
  {
    printf '#include <math.h>\n#include <stdint.h>\n#include <stdlib.h>\n#include "../src/example.h"\n';
    for number in "${CALLED_NUMBERS[@]}"; do
      [[ "${CALLS[number]}" =~ example_[a-z0-9_]+ ]];
      name=${BASH_REMATCH[0]};
      grep -E "^[a-z].*[ *]$name\(.*\);$" "$PROJECT_PATH/src/${FILES[number]}";
    done;
    printf 'int main(int argc, char *argv[]) {\n  switch (atoi(argv[argc - 1])) {\n';
    for number in "${CALLED_NUMBERS[@]}"; do
      printf '    case %s: %s; break;\n' "$number" "${CALLS[number]}";
    done;
    printf '    default: return 2;\n  }\n  return 0;\n}\n';
  } > "$PROJECT_PATH/build/calls.c";
  for number in "${CALLED_NUMBERS[@]}"; do
    sources+=("$PROJECT_PATH/src/${FILES[number]}");
  done;
  cd "$PROJECT_PATH/build" || exit 1;
  "$COMPILER" "${SANITIZER_JOB_FLAGS[@]}" -w -o calls-sanitizers.app calls.c "${sources[@]}" -lm;
  if [ $? -ne 0 ]; then
    fail "the calls of the mistakes did not compile with the sanitizers.";
  fi;
  clang "${CLANG_JOB_FLAGS[@]}" -o calls-clang.app calls.c "${sources[@]}" -lm;
  if [ $? -ne 0 ]; then
    fail "the calls of the mistakes did not compile with clang's check.";
  fi;
  "$COMPILER" "${PLAIN_JOB_FLAGS[@]}" -w -o calls-plain.app calls.c "${sources[@]}" -lm;
  if [ $? -ne 0 ]; then
    fail "the calls of the mistakes did not compile for Valgrind.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to compare the messages with the list, and to print each difference.
#
# Usage:
#   compare_messages || exit 1;
compare_messages() {
  local number=0;
  local found_count=0;
  local status=0;
  local message='';
  for number in "${!FILES[@]}"; do
    if [ ! -f "$PROJECT_PATH/src/${FILES[number]}" ]; then
      echo "mistakes.txt names ${FILES[number]}, and there is no such file.";
      status=1;
    elif [ "${JOBS[number]}" != 'nobody' ]; then
      found_count=$((found_count + 1));
      # The ^ marks the start of a line, because one file's name can be the end of another's.
      if ! sed 's/^/^/' "$PROJECT_PATH/messages.txt" | grep -F "^${FILES[number]} | ${JOBS[number]} | " | grep -qF -- "${TEXTS[number]}"; then
        echo "${FILES[number]}: ${JOBS[number]} no longer says: ${TEXTS[number]}";
        status=1;
      fi;
    fi;
  done;

  # The others must stay without a message, and so must the files without a mistake.
  while IFS= read -r message; do
    if [ -z "${FOUND_FILES[${message%% *}]:-}" ]; then
      echo "This is new. If it means the mistake, write it into mistakes.txt: $message";
      status=1;
    fi;
  done < <(grep -vE "$OTHER_MESSAGE_PATTERN" "$PROJECT_PATH/messages.txt");
  echo "The checks find $found_count of ${#FILES[@]} planted mistakes.";
  return "$status";
}

# Read the list.
FILES=();
JOBS=();
TEXTS=();
CALLS=();
CALLED_NUMBERS=();
declare -A FOUND_FILES=();
while IFS= read -r line; do
  if [[ "$line" == '#'* ]]; then
    continue;
  fi;
  IFS='|' read -r file _ job text call <<< "${line// | /|}";
  file=${file//-/_};
  if [ -n "$call" ]; then
    CALLED_NUMBERS+=("${#FILES[@]}");
  fi;
  if [ "$job" != 'nobody' ]; then
    FOUND_FILES[$file]=1;
  fi;
  FILES+=("$file");
  JOBS+=("$job");
  TEXTS+=("$text");
  CALLS+=("$call");
done < "$MISTAKES_PATH/mistakes.txt";

mkdir -p "$PROJECT_PATH/src" "$PROJECT_PATH/build" "$PROJECT_PATH/.github";
for file in "$MISTAKES_PATH"/*.[ch] "$MISTAKES_PATH"/*.md; do
  copy_mistake "${file##*/}";
done;
cd "$PROJECT_PATH" || exit 1;
prepare_flags;
WARNING_FLAGS=("${COMPILE_FLAGS[@]}" "$STACK_FLAG");
PLAIN_JOB_FLAGS=("${COMPILE_FLAGS[@]}");
prepare_flags "${SANITIZER_FLAGS[@]}";
SANITIZER_JOB_FLAGS=("${COMPILE_FLAGS[@]}");
prepare_flags "${CLANG_FLAGS[@]}";
CLANG_JOB_FLAGS=("${COMPILE_FLAGS[@]}");
JOB='analyzer';
prepare_flags;
ANALYZER_JOB_FLAGS=("${COMPILE_FLAGS[@]}");
build_calls;

# check_side_by_side() sets a trap of its own for its results. In a shell of its own,
# that doesn't replace the one above.
(
  "$SCRIPTS_PATH/names.sh" '' 'example' src/*.[ch] 2>&1 | print_messages names.sh;
  "$SCRIPTS_PATH/style.sh" src/*.[ch] src/*.md 2>&1 | print_messages style.sh;
  if [ -f "$SCRIPTS_PATH/reasons.sh" ]; then
    for file in src/*.md; do
      "$SCRIPTS_PATH/reasons.sh" "$file" 2>&1;
    done | print_messages reasons.sh;
  fi;
  "$SCRIPTS_PATH/statements.sh" src/*.[ch] 2>&1 | print_messages statements.sh;
  if [ -f "$SCRIPTS_PATH/forms.sh" ]; then
    "$SCRIPTS_PATH/forms.sh" src/*.[ch] 2>&1 | print_messages forms.sh;
  fi;
  if [ -f "$SCRIPTS_PATH/signatures.sh" ]; then
    "$SCRIPTS_PATH/signatures.sh" src/*.[ch] 2>&1 | print_messages signatures.sh;
  fi;
  if [ -f "$SCRIPTS_PATH/headers.sh" ]; then
    HEADER_WITHOUT_THREADS='none of these files is a main header' "$SCRIPTS_PATH/headers.sh" none.md src/*.h 2>&1 | print_messages headers.sh;
  fi;
  "$SCRIPTS_PATH/calls.sh" source '' src/*.[ch] 2>&1 | print_messages calls.sh;
  check_licenses;
  "$SCRIPTS_PATH/linters.sh" '' src/*.c -- -std="$C_STANDARD" -march="$MARCH" 2>&1 | print_messages linters.sh;
  # Some questions are about the public headers only, so the headers stand in include/ too.
  mkdir -p include && cp src/*.h include/;
  if [ -f "$SCRIPTS_PATH/queries.sh" ]; then
    "$SCRIPTS_PATH/queries.sh" '' $'public-int example_change\npublic-int example_clean' include/*.h src/*.c -- -std="$C_STANDARD" -march="$MARCH" 2>&1 | print_messages queries.sh;
  fi;
  check_side_by_side compile_mistake src/*.[ch];
  print_results;
  rm -rf "$RESULTS_PATH";
  check_side_by_side run_mistake "${CALLED_NUMBERS[@]}";
  print_results;
  exit 0;
) > "$PROJECT_PATH/messages.txt";
if [ $? -ne 0 ]; then
  fail "the mistakes could not be checked.";
fi;
if [ "$ACTION" = 'messages' ]; then
  sort -u "$PROJECT_PATH/messages.txt";
  exit 0;
fi;
compare_messages;
