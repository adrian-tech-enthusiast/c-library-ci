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

# @file self-test.sh
# @brief Checks that each job passes on a sound library and fails on a faulty one.
#
# Each case copies the example library to a folder of its own, changes one
# thing there, runs some jobs and compares how each one ends. The cases need
# no network: the pins come from a repository the test makes. They run at the
# same time, as many as the machine has cores. One that still runs after
# CASE_SECONDS is stopped, and counts as failed.
#
# @usage
#   tests/self-test.sh           # every case
#   tests/self-test.sh a_leak    # the ones named
#
# Environment:
#   CASE_SECONDS    the time one case may take; 300 by default

# Find the repository, and make a folder for the cases. This script starts itself again for
# each case, and then CASES_PATH names the folder that is there already. The case itself
# doesn't see it: some cases start this script too.
script_path=$(readlink -f "$0");
tests_path=$(dirname "$script_path");
REPOSITORY_PATH=$(dirname "$tests_path");
WORK_PATH=${CASES_PATH:-};
IS_ONE_CASE='yes';
unset CASES_PATH;
if [ -z "$WORK_PATH" ]; then
  IS_ONE_CASE='no';
  WORK_PATH=$(mktemp -d);
  if [ $? -ne 0 ]; then
    echo "Error: cannot create a folder for the cases." >&2;
    exit 1;
  fi;
  trap 'rm -rf "$WORK_PATH"' EXIT;
fi;
CASE_SECONDS=${CASE_SECONDS:-300};

# The jobs, from the example's own build.sh, with the scripts beside it.
CHECKS='unit-tests sanitizers thread-sanitizer valgrind analyzer linters coverage';
export C_LIBRARY_CI_PATH="$REPOSITORY_PATH";
export MARCH=x86-64-v2;
unset DEV_PREFIX GH_TOKEN OWN_TOKEN MEMORY_LIMIT EXAMPLE_SECONDS LOCPATH GITHUB_BASE_REF GITHUB_REF;
# Less than a case has, so the job says which program it was.
export TEST_SECONDS=120;

# The settings that allow the risky functions of a job.
EVERY_JOB='MEMORY_CALLS FILE_CALLS STREAM_CALLS MESSAGE_CALLS NUMBER_CALLS RANDOM_CALLS CLOCK_CALLS SURROUNDINGS_CALLS THREAD_CALLS';

# The files that the repository has. A new kind is added here when it is no script.
KNOWN_FILE_PATTERN='(\.(c|h|sh|md|yml|txt|svg|conf|cff)|^\.gitignore|^LICENSE|^NOTICE)$';
# A call of another language's program: at the start of a line, after a mark that
# ends a command, or after a word that a command can follow.
OTHER_LANGUAGE_PATTERN='(^|[;|&(`!]|(^|[[:space:]])(run:|if|while|until|then|do|else|exec|env|xargs)[[:space:]])[[:space:]]*(g?awk|mawk|python[0-9.]*|perl|ruby|node|lua|php|tclsh)([[:space:]]|$)';

# Function to report that a case didn't end as it should.
#
# Arguments:
#   $1 - What went wrong.
#
# Usage:
#   report "the job passed.";
report() {
  local problem=$1;
  echo "$problem" >> "$CASE_PATH/problems.txt";
}

# Function to replace a text that is in a file once; a case whose change no
# longer applies must not pass.
#
# Arguments:
#   $1 - The file, from the library's folder.
#   $2 - The text.
#   $3 - What replaces it.
#
# Usage:
#   replace src/example.c 'memcpy(' 'memmove(';
replace() {
  local file=$1;
  local old_text=$2;
  local new_text=$3;
  local content='';
  local rest='';
  content=$(cat "$file");
  rest=${content#*"$old_text"};
  if [ "$rest" = "$content" ] || [ "${rest#*"$old_text"}" != "$rest" ]; then
    report "cannot change $file: it does not hold this once: $old_text";
    return 1;
  fi;
  printf '%s\n' "${content%%"$old_text"*}$new_text$rest" > "$file";
}

# Function to add C code from tests/data/ to a file, above example_add() and its comment.
#
# Arguments:
#   $1 - The file, from the library's folder.
#   $2 - The name of the file in tests/data/.
#
# Usage:
#   add_code src/example.c wrong-names.c;
add_code() {
  local file=$1;
  local added_file=$2;
  local added_code='';
  local code_above='';
  local old_code='';
  added_code=$(cat "$REPOSITORY_PATH/tests/data/$added_file");
  code_above=$(cat "$file");
  code_above=${code_above%%'int example_add('*};
  old_code="/**${code_above##*'/**'}int example_add(";
  replace "$file" "$old_code" "$added_code"$'\n\n'"$old_code";
}

# Function to name each public function that returns an int in this case. The linters refuse the
# others, and a name that no header has any more.
#
# Arguments:
#   $@ - The names.
#
# Usage:
#   allow_ints example_add example_double;
allow_ints() {
  local entries='';
  local name='';
  for name in "$@"; do
    entries+="${entries:+; }$name: is a number of this test";
  done;
  sed -i '/^INT_RESULTS=/d' .github/library.conf;
  echo "INT_RESULTS=\"$entries\"" >> .github/library.conf;
}

# Function to name a source in the README, which says what each one does.
#
# Arguments:
#   $1 - The file, from the library's folder.
#
# Usage:
#   name_source src/planted.c;
name_source() {
  local file=$1;
  if [ -f README.md ]; then
    sed -i "s|^Each file in .src/. is one part:\$|&\n\n- \`${file##*/}\` has what this case adds.|" README.md;
  fi;
}

# Function to name functions in the README. Each one of a header has to stand there.
#
# Arguments:
#   $@ - The names.
#
# Usage:
#   name_functions example_double example_half;
name_functions() {
  local lines='';
  lines=$(printf -- '- `%s()` is what this case adds.\\n' "$@");
  sed -i "0,/^# .*/s//&\n\n${lines%\\n}/" README.md;
}

# Function to start a C file with the block that says what it is. Each file needs one,
# and each source its place in the README.
#
# Arguments:
#   $1 - The file, from the library's folder.
#
# Usage:
#   start_file src/planted.c;
start_file() {
  local file=$1;
  printf '%s\n' '/**' " * @file ${file##*/}" ' * @brief Hold what this case adds.' ' */' '' > "$file";
  if [[ "$file" == src/*.c ]]; then
    name_source "$file";
  fi;
}

# Function to make a file of the library from C code in tests/data/.
#
# Arguments:
#   $1 - The name of the file in tests/data/.
#   $2 - The new file, from the library's folder.
#
# Usage:
#   add_file leaks.c src/planted.c;
add_file() {
  local added_file=$1;
  local file=$2;
  start_file "$file";
  cat "$REPOSITORY_PATH/tests/data/$added_file" >> "$file";
}

# Function to take the free() out of the program that prints the greeting. Nothing changes
# its text any more, so it points to a const char.
#
# Usage:
#   leave_free_out;
leave_free_out() {
  replace tests/greeting_main.c '  free(greeting);' '';
  replace tests/greeting_main.c 'char *greeting =' 'const char *greeting =';
}

# Function to run one job, and to compare how it ends.
#
# Arguments:
#   $1 - "passes" or "fails".
#   $2 - The job, with its argument if it has one.
#   $3 - A text its output must hold; may be left out.
#
# Usage:
#   expect fails valgrind 'definitely lost';
expect() {
  local expected=$1;
  local job=$2;
  local message=${3:-};
  local log_file='';
  local result='passes';
  log_file="$CASE_PATH/${job%% *}.log";
  # The job and its argument are meant to split.
  .github/build.sh $job > "$log_file" 2>&1 || result='fails';
  if [ "$result" != "$expected" ]; then
    report "$job $result; expected: $expected. Its last lines:";
    tail -n 15 "$log_file" >> "$CASE_PATH/problems.txt";
  elif [ -n "$message" ] && ! grep -qF -- "$message" "$log_file"; then
    report "$job $result, but without the text: $message";
    tail -n 15 "$log_file" >> "$CASE_PATH/problems.txt";
  fi;
}

# Function to check which of the checks fail; the others must pass.
#
# Arguments:
#   $1 - The checks that must fail, separated by spaces.
#   $2 - A text the output of each of those must hold; may be left out.
#
# Usage:
#   expect_failures 'sanitizers valgrind';
expect_failures() {
  local failing_checks=$1;
  local message=${2:-};
  local check='';
  for check in $CHECKS; do
    if [[ " $failing_checks " == *" $check "* ]]; then
      expect fails "$check" "$message";
    else
      expect passes "$check";
    fi;
  done;
}

# Function to count the lines of a job's last output that hold a text.
#
# Arguments:
#   $1 - The job.
#   $2 - The text.
#   $3 - How many lines must hold it.
#
# Usage:
#   expect_lines unit-tests 'write it in' 6;
expect_lines() {
  local job=$1;
  local text=$2;
  local expected_count=$3;
  local count='';
  count=$(grep -cF -- "$text" "$CASE_PATH/$job.log");
  if [ "$count" != "$expected_count" ]; then
    report "$job wrote $count line(s) with the text: $text; expected: $expected_count.";
  fi;
}

# Function to check that a file holds the lines it should, and no others.
#
# Arguments:
#   $1 - The file, from the library's folder.
#   $2... - The lines; the comments of the file don't count.
#
# Usage:
#   expect_content .github/coverage.txt 'src/example.c | example_add | return 1; | no test yet';
expect_content() {
  local file=$1;
  local expected='';
  local content='';
  shift 1;
  expected=$(printf '%s\n' "$@");
  content=$(grep -v '^ *#' "$file");
  if [ "$content" != "$expected" ]; then
    report "$file holds: $content";
  fi;
}

# Function to check what a badge says, its color and its width.
#
# Arguments:
#   $1 - The picture, from the library's folder.
#   $2 - Its title.
#   $3 - The color behind the value.
#   $4 - Its width in pixels.
#
# Usage:
#   expect_picture .github/coverage.svg 'coverage: 100%' '#4c1' 104;
expect_picture() {
  local file=$1;
  local title=$2;
  local color=$3;
  local width=$4;
  if ! grep -qF "<title>$title</title>" "$file" || ! grep -qF "fill=\"$color\"" "$file" || ! grep -qF "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"$width\"" "$file"; then
    report "$file is not \"$title\" on $color, $width pixels wide.";
  fi;
}

# Function to compare what a script reports on some files with what it should
# report.
#
# Arguments:
#   $1 - The script.
#   $2 - The file with the expected report.
#   $3... - What the script gets: the files to check, from the library's folder.
#
# Usage:
#   expect_report style.sh "$CASE_PATH/expected.txt" src/one.c src/two.c;
expect_report() {
  local script=$1;
  local expected_file=$2;
  local differences='';
  shift 2;
  if "$REPOSITORY_PATH/scripts/$script" "$@" > "$CASE_PATH/report.log" 2>&1; then
    report "$script passes; expected: fails.";
  fi;
  differences=$(diff "$expected_file" "$CASE_PATH/report.log");
  if [ -n "$differences" ]; then
    report "$script reports something else: $differences";
  fi;
}

# Function to check that a script reports nothing on some files: it passes, and prints no line. A
# mistake of the script itself shows only there, because bash goes on after most of them.
#
# Arguments:
#   $1 - The script.
#   $2... - What the script gets: the files to check, from the library's folder.
#
# Usage:
#   expect_no_report readme.sh README.md LICENSE;
expect_no_report() {
  local script=$1;
  shift;
  if ! "$REPOSITORY_PATH/scripts/$script" "$@" > "$CASE_PATH/report.log" 2>&1; then
    report "$script fails; expected: passes. $(cat "$CASE_PATH/report.log")";
  elif [ -s "$CASE_PATH/report.log" ]; then
    report "$script passes; expected: without a line. $(cat "$CASE_PATH/report.log")";
  fi;
}

# Function to check that a script can't do its work, and says why.
#
# Arguments:
#   $1 - A text that its message must hold.
#   $2 - The script.
#   $3... - What the script gets.
#
# Usage:
#   expect_reason 'No such file' includes.sh src/one.c -- -std=c11;
expect_reason() {
  local reason=$1;
  local script=$2;
  shift 2;
  if "$REPOSITORY_PATH/scripts/$script" "$@" > "$CASE_PATH/report.log" 2>&1; then
    report "$script passes; expected: fails with the text: $reason";
  elif ! grep -qF -- "$reason" "$CASE_PATH/report.log"; then
    report "$script fails without the text: $reason. $(cat "$CASE_PATH/report.log")";
  fi;
}

# Function to give the library another version. Its README names the file of a release, which has
# the main version in its name.
#
# Arguments:
#   $1 - The version.
#
# Usage:
#   set_version 2.0.0;
set_version() {
  local version=$1;
  sed -i "s/^version: .*/version: $version/" CITATION.cff;
  sed -i "s/libexample\.so\.[0-9]*/libexample.so.${version%%.*}/" README.md;
}

# Function to take the license out of the library, for a case whose new files name no author.
#
# Usage:
#   drop_license;
drop_license() {
  rm LICENSE NOTICE;
}

# Function to start files of a case with the box of the license, as the example's files have it.
#
# Arguments:
#   $1... - The files, in C.
#
# Usage:
#   add_box include/extra.h;
add_box() {
  local file='';
  for file in "$@"; do
    sed '/^\*\/$/q' "$REPOSITORY_PATH/example/src/example.c" > "$CASE_PATH/box.txt";
    echo >> "$CASE_PATH/box.txt";
    cat "$file" >> "$CASE_PATH/box.txt";
    cp "$CASE_PATH/box.txt" "$file";
  done;
}

# Function to take the example code out of the README, and leave the other sections.
#
# Usage:
#   remove_readme_code;
remove_readme_code() {
  sed -i '/^## Example/,/^## Contributing/{/^## Contributing/!d}' README.md;
}

# Function to check that a file is there, or that it is not.
#
# Arguments:
#   $1 - "present" or "absent".
#   $2 - The file, from the library's folder.
#
# Usage:
#   expect_file present bin/libexample.so;
expect_file() {
  local expected=$1;
  local file=$2;
  local found='absent';
  if [ -e "$file" ]; then
    found='present';
  fi;
  if [ "$found" != "$expected" ]; then
    report "$file is $found; expected: $expected.";
  fi;
}

# Function to make a repository with a small library, and to pin it: libword
# v1.0.0, whose word_copy() the example's greeting test then calls.
#
# Arguments:
#   $1 - "public" or "private".
#
# Usage:
#   add_pin public;
add_pin() {
  local visibility=$1;
  local pin_path="$CASE_PATH/pins/libword.git";
  mkdir -p "$pin_path/include" "$pin_path/src";
  # Its risky calls don't count either.
  printf '%s\n' '#ifndef WORD_H' '#define WORD_H' '#define WORD_FORMAT "s"' '#include <string.h>' 'char* word_copy(const char *word);' \
    'static inline void word_write(char *place, const char *word) { strcpy(place, word); }' '#endif /* WORD_H */' > "$pin_path/include/word.h";
  # Its unused parameter would fail this library's flags; a pin's warnings don't count.
  printf '%s\n' '#include <stdlib.h>' '#include <string.h>' '#include "../include/word.h"' 'static int unused(int number) { return 0; }' \
    'size_t word_internal_size(const char *word) { return strlen(word) + 1; }' \
    'char* word_copy(const char *word) {' '  char *copy = malloc(word_internal_size(word));' '  if (copy != NULL) {' '    strcpy(copy, word);' '  }' '  return copy;' '}' > "$pin_path/src/word.c";
  git -C "$pin_path" init --quiet;
  git -C "$pin_path" add .;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add the library';
  git -C "$pin_path" tag v1.0.0;
  export PINS_URL="file://$CASE_PATH/pins";

  # Pin it, link it and use it.
  printf '# The pins.\nlibword v1.0.0 %s\n' "$visibility" > .github/deps.txt;
  echo 'LINK="-lword"' >> .github/library.conf;
  replace tests/greeting_main.c '#include <stdlib.h>' $'#include <stdlib.h>\n#include <word.h>';
  replace tests/greeting_main.c 'char *greeting = example_repeat("hello ", 2);' $'char *word = word_copy("hello ");\n  char *greeting = example_repeat(word, 2);\n  free(word);';
}

# Function to let libword bring a header for the analyzer, under a new tag.
#
# Arguments:
#   $1 - The header's name.
#
# Usage:
#   add_analyzer_header word_analyzer.h;
add_analyzer_header() {
  local header_name=$1;
  local pin_path="$CASE_PATH/pins/libword.git";
  cp "$REPOSITORY_PATH/tests/data/word_analyzer.h" "$pin_path/include/$header_name";
  git -C "$pin_path" add .;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add a header for the analyzer';
  git -C "$pin_path" tag v1.1.0;
  sed -i 's/^libword v1.0.0/libword v1.1.0/' .github/deps.txt;
}

# Function to let the example lose a word of libword on a path that no test takes.
#
# Arguments:
#   $1 - How the source gets word_copy(): an #include, or its declaration.
#
# Usage:
#   lose_a_word '#include <word.h>';
lose_a_word() {
  local declaration=$1;
  replace src/example.c '#include <string.h>' "#include <string.h>"$'\n'"$declaration";
  replace src/example.c '  // Allocate the result' $'  char *word = word_copy("lost");\n  if (word == NULL || count == 123456) {\n    return NULL;\n  }\n  free(word);\n\n  // Allocate the result';
}

# The cases. Each starts in its own copy of the example.

case_a_sound_library() {
  expect_failures '';
  expect_file present bin/libexample.so;
  expect_file present bin/libexample.a;
  expect_file present bin/libexample.app;
  expect_file absent bin/libexample.app-main.o;

  # Programs find the shared library by the name it holds, which has the main version. The build
  # of a program takes the link beside it.
  expect_file present bin/libexample.so.1;
  if ! readelf -d bin/libexample.so.1 | grep -qF 'soname: [libexample.so.1]'; then
    report "bin/libexample.so.1 does not hold its name.";
  fi;
  if [ "$(readlink bin/libexample.so)" != 'libexample.so.1' ]; then
    report "bin/libexample.so is no link to libexample.so.1.";
  fi;
}

case_no_job_named() {
  expect passes '' 'libexample: unit-tests passed.';
  expect_file present bin/libexample.so;
}

case_a_failing_test() {
  replace tests/main.c 'sum == 5' 'sum == 6';
  expect_failures 'unit-tests sanitizers valgrind coverage' 'FAIL: two numbers are added';
  # The counts of tests that fail say nothing.
  expect_lines coverage '% of' 0;
}

case_a_changed_output() {
  echo 'hello' > tests/expected/greeting.txt;
  expect_failures 'unit-tests sanitizers valgrind coverage' "the greeting test's output is not tests/expected/greeting.txt";
}

case_a_leak() {
  leave_free_out;
  expect_failures 'sanitizers valgrind';
}

# No test takes the path that leaks, so only the analyzer can see it.
case_a_leak_no_test_reaches() {
  replace src/example.c '  // Allocate the result' $'  char *copy = malloc(1);\n  if (copy == NULL || count == 123456) {\n    return NULL;\n  }\n  free(copy);\n\n  // Allocate the result';
  expect passes 'coverage write';
  expect_failures 'analyzer' 'leak of';
}

case_a_write_past_the_end() {
  replace src/example.c 'malloc(text_length * count + 1)' 'malloc(text_length * count + (count == 0))';
  expect_failures 'sanitizers valgrind';
}

case_a_value_read_before_it_is_set() {
  replace src/example.c "  result[text_length * count] = '\\0';" '';
  expect fails valgrind 'uninitialised value';
}

case_a_signed_overflow() {
  replace src/example.c '  // Refuse a sum' $'  int early_sum = first + second;\n  if (early_sum == 7) {\n    *sum = early_sum;\n  }\n\n  // Refuse a sum';
  expect passes 'coverage write';
  expect_failures 'sanitizers' 'signed integer overflow';
}

case_a_conversion_that_loses_digits() {
  replace src/example.c '*sum = first + second;' $'double exact_sum = (double)first + second;\n  *sum = exact_sum;';
  # The coverage check leaves the warnings to the others.
  # So does the analyzer's: it prints what the analyzer finds.
  expect_failures 'unit-tests sanitizers valgrind' 'may change value';
  # A library that isn't ready leaves the warnings on top out.
  echo 'STRICT_WARNINGS="no"' >> .github/library.conf;
  expect_failures '';
}

case_a_language_extension() {
  replace src/example.c 'if (sum == NULL)' $'typeof(first) copy = first;\n  if (sum == NULL || copy != first)';
  expect fails unit-tests;
  echo 'C_STANDARD="gnu17"' >> .github/library.conf;
  expect passes unit-tests;
}

case_a_header_that_needs_another_first() {
  replace include/example.h $'#include <stddef.h>\n\n' '';
  # The coverage check compiles each header alone too, and so does the one that looks for headers without a use.
  expect_failures 'unit-tests linters coverage';
  expect_lines unit-tests 'a header does not compile on its own' 1;
  expect_lines linters "include/example.h doesn't compile, so nobody knows which headers it needs" 1;
  expect_lines coverage 'a header does not compile on its own' 1;
}

case_a_system_header_in_quotes() {
  replace include/example.h '#include <stddef.h>' '#include "stddef.h"';
  expect_failures 'unit-tests' 'write #include <stddef.h>';
}

case_two_sources_with_one_name() {
  mkdir src/more;
  start_file src/more/example.c;
  printf '%s\n' '/**' ' * The largest number.' ' */' '#define LARGEST_NUMBER 9' >> src/more/example.c;
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures "${CHECKS/ linters/}" 'two source files share a name';
}

# Only the unit tests job reads the README, and its messages name its lines.
case_a_readme_example() {
  expect_failures '';
  expect passes unit-tests 'README.md: 1 example(s) compiled and run, 1 fragment(s) left out.';
  replace README.md '#include <stdlib.h>' '';
  expect_failures 'unit-tests linters' 'README.md:33:3: error';
  expect fails unit-tests 'README.md: example 1, on line 22, does not compile.';
}

case_a_readme_example_of_an_old_function() {
  replace README.md 'example_repeat("hello ", 2)' 'example_twice("hello ")';
  expect fails unit-tests 'example_twice';
}

case_a_readme_example_with_a_warning() {
  replace README.md '  free(text);' $'  int count = 2;\n  free(text);';
  expect fails unit-tests 'unused variable';
  replace README.md $'  int count = 2;\n  free(text);' '  free(text + 0b0);';
  expect fails unit-tests 'binary constants';
}

case_a_readme_example_that_crashes() {
  replace README.md '  free(text);' '  abort();';
  expect fails unit-tests 'example 1, on line 22, crashed: exit code 134';
}

case_a_readme_example_that_never_ends() {
  export EXAMPLE_SECONDS=1;
  replace README.md '  free(text);' $'  free(text);\n  while (getchar() != 0) {\n  }';
  expect fails unit-tests 'example 1, on line 22, still ran after 1 seconds';
}

case_a_readme_example_that_ends_with_an_error() {
  replace README.md '  return EXIT_SUCCESS;' '  return 3;';
  expect fails unit-tests 'ended with exit code 3';
  echo 'FAILING_EXAMPLES="1"' >> .github/library.conf;
  expect passes unit-tests;
  replace README.md '  return 3;' '  return EXIT_SUCCESS;';
  expect fails unit-tests 'ended without an error';
  replace .github/library.conf 'FAILING_EXAMPLES="1"' 'FAILING_EXAMPLES="2"';
  expect fails unit-tests 'names example 2, but README.md has 1';
  replace .github/library.conf 'FAILING_EXAMPLES="2"' 'FAILING_EXAMPLES="all"';
  expect_failures "$CHECKS" 'FAILING_EXAMPLES must hold';
}

case_a_readme_example_that_prints_something_else() {
  expect passes unit-tests 'README.md: 1 of 1 example(s) print what the README shows.';
  replace README.md '[hello hello ]' '[hello hello]';
  expect fails unit-tests "README.md: example 1, on line 22, doesn't print what the README shows.";
  expect_lines unit-tests '< [hello hello]' 1;
  expect_lines unit-tests '> [hello hello ]' 1;

  # With a reason it passes, and the log shows the reason. Without a difference it's too much.
  echo 'SPECIAL_EXAMPLES="1 differs: the text changes with each run."' >> .github/library.conf;
  expect passes unit-tests "==> README.md: example 1, on line 22, isn't compared: the text changes with each run.";
  expect_lines unit-tests 'README.md: 0 of 1 example(s) print what the README shows.' 1;
  replace README.md '[hello hello]' '[hello hello ]';
  expect fails unit-tests 'Take the entry out.';
}

# Only the first line behind the example can be the sentence with the output, and a block behind
# the next heading belongs to something else.
case_a_readme_example_without_its_output() {
  local fence='```';
  local shown='';
  local missing="README.md: example 1, on line 22, prints something, and the README doesn't show it.";
  shown=$(printf '%s\n' 'It prints:' '' "${fence}text" '[hello hello ]' "$fence");
  replace README.md "$shown" 'It prints a text.';
  expect fails unit-tests "$missing";
  replace README.md 'It prints a text.' 'It prints `[hello hello ]`, and then it ends.';
  expect passes unit-tests 'README.md: 1 of 1 example(s) print what the README shows.';
  replace README.md 'It prints `[hello hello ]`, and' $'It says this:\n\nIt prints `[hello hello ]`, and';
  expect fails unit-tests "$missing";
  replace README.md 'It says this:' $'## The output\n\n'"$shown";
  expect fails unit-tests "$missing";
  replace README.md '## The output' $'```bash\ngcc my_program.c -lexample\n```';
  expect passes unit-tests 'README.md: 1 of 1 example(s) print what the README shows.';
  replace README.md $'```bash\ngcc my_program.c -lexample\n```' $'```c\nint count = 0;\n```';
  expect fails unit-tests "$missing";
}

# Its first block is the file, and the second one is the output. The program reads the file by its
# name and from the standard input, and its message comes in the order of the lines.
case_a_readme_example_that_reads_a_file() {
  local fence='```';
  printf '%s\n' '' '## A file' '' "${fence}c" '#include <stdio.h>' '#include <stdlib.h>' '' 'int main(void) {' '  FILE *file = fopen("words.txt", "r");' '  if (file == NULL) {' \
    '    fprintf(stderr, "Error: there is no words.txt.\n");' '    return EXIT_FAILURE;' '  }' '  int letter = getc(file);' '  printf("%c\n", letter);' '  fprintf(stderr, "Now the input:\n");' '  letter = getchar();' '  printf("%c\n", letter);' \
    '  fclose(file);' '  return EXIT_SUCCESS;' '}' "$fence" '' 'With this file:' '' "${fence}text" 'word' "$fence" '' 'it prints:' '' "${fence}text" 'w' 'Now the input:' 'w' "$fence" >> README.md;
  expect fails unit-tests 'README.md: example 2, on line 77, ended with exit code 1.';
  expect_lines unit-tests 'Error: there is no words.txt.' 1;
  echo 'FAILING_EXAMPLES="2"' >> .github/library.conf;
  expect passes unit-tests "==> README.md: example 2, on line 77, isn't compared: it ends with an error here";
  replace .github/library.conf 'FAILING_EXAMPLES="2"' 'SPECIAL_EXAMPLES="2 reads words.txt: the reader has to bring the words."';
  expect passes unit-tests 'README.md: 2 of 2 example(s) print what the README shows.';

  # It is compared too when it ends with an error, because it has all that it needs.
  replace README.md $'  fclose(file);\n  return EXIT_SUCCESS;' $'  fclose(file);\n  return EXIT_FAILURE;';
  expect fails unit-tests 'README.md: example 2, on line 77, ended with exit code 1.';
  echo 'FAILING_EXAMPLES="2"' >> .github/library.conf;
  expect passes unit-tests 'README.md: 2 of 2 example(s) print what the README shows.';
  replace README.md $'Now the input:\nw' $'Now the input:\nx';
  expect fails unit-tests "README.md: example 2, on line 77, doesn't print what the README shows.";
  sed -i '/^With this file:/,$d' README.md;
  expect fails unit-tests 'README.md: example 2, on line 77, reads words.txt, says SPECIAL_EXAMPLES of library.conf, but no block';
}

# Each command of the block is a run of the program. One of them ends with an error.
case_a_readme_example_with_commands() {
  local fence='```';
  printf '%s\n' '' '## A program' '' "${fence}c" '#include <stdio.h>' '#include <stdlib.h>' '' 'int main(int argc, char *argv[]) {' '  if (argc < 2) {' '    fprintf(stderr, "Error: a word is missing.\n");' \
    '    return EXIT_FAILURE;' '  }' '  printf("%d: %s\n", argc, argv[argc - 1]);' '  return EXIT_SUCCESS;' '}' "$fence" '' 'It answers:' '' "${fence}console" '$ ./words one two' '3: two' '' \
    '$ ./words' 'Error: a word is missing.' "$fence" >> README.md;
  expect fails unit-tests 'README.md: example 2, on line 77, ended with exit code 1.';
  echo 'FAILING_EXAMPLES="2"' >> .github/library.conf;
  expect passes unit-tests 'README.md: 2 of 2 example(s) print what the README shows.';
  replace README.md '3: two' '2: two';
  expect fails unit-tests "README.md: example 2, on line 77, doesn't print what the README shows.";
  replace README.md '$ ./words one two' '$ ./words "one two"';
  expect fails unit-tests 'the check starts the command "./words "one two"" without a shell';

  # The error counts too when a command behind it goes well.
  replace README.md $'$ ./words "one two"\n2: two\n\n$ ./words\nError: a word is missing.' $'$ ./words\nError: a word is missing.\n\n$ ./words one two\n3: two';
  expect passes unit-tests 'README.md: 2 of 2 example(s) print what the README shows.';

  # Without a command the example can't run, and a reason doesn't change that.
  sed -i 's/^\$ \.\/words/% .\/words/' README.md;
  echo 'SPECIAL_EXAMPLES="2 differs: it changes each time."' >> .github/library.conf;
  expect fails unit-tests 'README.md: example 2, on line 77, has a console block without a command';
}

# A program that prints for ever fills no disk, and an endless line doesn't fill the log.
case_a_readme_example_that_prints_for_ever() {
  local log_size=0;
  replace README.md '  free(text);' $'  free(text);\n  while (puts("again") != EOF) {\n  }\n  abort();';
  expect fails unit-tests 'README.md: example 1, on line 22, crashed: exit code';
  replace README.md 'puts("again")' "putchar('a')";
  expect fails unit-tests 'README.md: example 1, on line 22, crashed: exit code';
  log_size=$(wc -c < "$CASE_PATH/unit-tests.log");
  if [ "$log_size" -gt 100000 ]; then
    report "the log has $log_size bytes.";
  fi;
}

case_the_special_examples_of_a_library() {
  local entry='';
  echo 'SPECIAL_EXAMPLES=""' >> .github/library.conf;
  for entry in 'all' '1' '1 differs' '1 reads: the reader has the file' '1 reads ../words.txt: the reader has it' '1 differs: it changes each time;2 differs: it changes each time'; do
    sed -i "s|^SPECIAL_EXAMPLES=.*|SPECIAL_EXAMPLES=\"$entry\"|" .github/library.conf;
    expect fails unit-tests "library.conf: SPECIAL_EXAMPLES can't have the entry \"$entry\".";
  done;
  sed -i 's|^SPECIAL_EXAMPLES=.*|SPECIAL_EXAMPLES="1 differs: time"|' .github/library.conf;
  expect_failures "$CHECKS" 'SPECIAL_EXAMPLES must hold the reason why example 1 is special.';
  sed -i 's|^SPECIAL_EXAMPLES=.*|SPECIAL_EXAMPLES="1 reads words.txt: the reader has it; 1 differs: it has the time"|' .github/library.conf;
  expect fails unit-tests 'SPECIAL_EXAMPLES names example 1 twice.';
  sed -i 's|^SPECIAL_EXAMPLES=.*|SPECIAL_EXAMPLES="2 differs: each line has the time"|' .github/library.conf;
  expect fails unit-tests 'SPECIAL_EXAMPLES names example 2, but README.md has 1.';
}

# The job links an example with every library of LINK. A user has only the commands, one
# with the shared libraries and one with the static ones. The one with -c links nothing.
case_the_commands_of_a_readme() {
  add_pin public;
  remove_readme_code;
  name_functions example_add;
  printf '%s\n' '## Example' '```bash' 'gcc -Ianalyzer -c my_program.c' 'gcc my_program.c -o my_program -lexample' 'gcc -o my_program my_program.c libexample.a libword.a' '```' '```c' \
    '#include <stdlib.h>' '#include <word.h>' 'int main(void) {' '  char *word = word_copy("hello");' '  free(word);' '  return 0;' '}' '```' >> README.md;
  expect fails unit-tests 'README.md: the command with "-lexample" links none of the examples.';
  replace README.md ' -lexample' ' -lexample -lword';
  expect passes unit-tests;
  replace README.md ' libexample.a libword.a' ' libexample.a';
  expect fails unit-tests 'README.md: the command with "libexample.a" links none of the examples.';

  # A second example that needs less: now each command links one, and the first example has none.
  replace README.md ' -lexample -lword' ' -lexample';
  printf '%s\n' '```c' 'int main(void) {' '  return 0;' '}' '```' >> README.md;
  expect fails unit-tests 'README.md: no gcc command links the example in block_';
  expect_lines unit-tests 'word_copy' 1;
}

# Fragments too, and the headers of the pins; a user's own header is fine.
case_an_installed_header_in_quotes() {
  add_pin public;
  replace README.md 'int sum = 0;' $'#include "own.h"\nint sum = 0;';
  expect passes unit-tests;
  replace README.md '#include "own.h"' '#include "word.h"';
  expect_failures 'unit-tests' 'README.md: write #include <word.h>';
  replace README.md '#include "word.h"' '';
  replace README.md '#include <example.h>' '#include "example.h"';
  expect fails unit-tests 'README.md: write #include <example.h>';
}

# The example uses a pin, stands in a list with its output, writes a file, and finds no input.
case_a_readme_example_in_a_list() {
  add_pin public;
  printf '%s\n' '1. Copy a word:' '' '    ```C' '    #include <stdio.h>' '    #include <stdlib.h>' '    #include <word.h>' '' '    int main() {' \
    '      char *word = word_copy("hello");' '      FILE *file = fopen("word.txt", "wx");' '      if (word == NULL || file == NULL || getchar() != EOF) {' '        perror("word.txt");' '        return 1;' '      }' \
    '      fputs(word, file);' '      fclose(file);' '      free(word);' '      printf("done\n  twice\n");' '      return 0;' '    }' '    ```' '' '    It prints:' '' '    ```text' '    done' '      twice' '    ```' >> README.md;
  expect passes unit-tests 'README.md: 2 example(s) compiled and run, 1 fragment(s) left out.' <<< 'an answer';
  expect_lines unit-tests 'README.md: 2 of 2 example(s) print what the README shows.' 1;
  expect passes unit-tests;
  expect_file absent word.txt;
}

# Each wrong name is listed once, with its first place, and all in one run.
case_names_written_another_way() {
  expect_failures '';
  add_code src/example.c wrong-names.c;
  expect fails unit-tests 'exampleKind is the name of a type, after "enum": write it in snake_case.';
  expect fails unit-tests 'EXAMPLE_PAIR is the name of a type, after "struct": write it in snake_case.';
  expect fails unit-tests 'kind_two is a value of an enum: write it in capitals.';
  expect fails unit-tests 'one_more is a macro: write it in capitals.';
  expect fails unit-tests 'firstValue has capitals and small letters: write it in snake_case.';
  expect fails unit-tests 'secondValue has capitals and small letters: write it in snake_case.';
  expect fails unit-tests 'HALF is a function or a variable: write it in snake_case.';
  expect fails unit-tests 'PAIRS is a function or a variable: write it in snake_case.';
  expect fails unit-tests 'WORD is a function or a variable: write it in snake_case.';
  expect_lines unit-tests 'write it in' 9;
}

# Each place is listed with its line, and all in one run.
case_code_written_another_way() {
  expect_failures '';
  cp "$REPOSITORY_PATH/tests/data/wrong-style.h" include/wrong_style.h;
  cp "$REPOSITORY_PATH/tests/data/wrong-style.c" src/wrong_style.c;
  expect fails unit-tests 'include/wrong_style.h:2: start the header with #ifndef WRONG_STYLE_H.';
  expect fails unit-tests 'include/wrong_style.h:3: write #define WRONG_STYLE_H under the #ifndef.';
  expect fails unit-tests 'include/wrong_style.h:11: the doc comment of the field says "@var int width.": write "@var int size.".';
  expect fails unit-tests 'include/wrong_style.h:25: the doc comment says "@param struct example_box* box": write "@param struct example_box *box".';
  expect fails unit-tests 'include/wrong_style.h:25: the doc comment says "@param int count": write "@param size_t count".';
  expect fails unit-tests 'include/wrong_style.h:25: the doc comment says "@return int": write "@return struct example_box*".';
  expect fails unit-tests 'include/wrong_style.h:33: the doc comment has 0 @param, and the function 1 parameters.';
  expect fails unit-tests 'include/wrong_style.h:33: the doc comment has a @return, and the function returns nothing.';
  expect fails unit-tests 'include/wrong_style.h: end the header with #endif // WRONG_STYLE_H.';
  expect fails unit-tests 'src/wrong_style.c:1: write a comment outside a function as a doc comment, /** ... */.';
  expect fails unit-tests 'src/wrong_style.c:6: the function has no doc comment.';
  expect fails unit-tests 'src/wrong_style.c:7: indent with 2 spaces for each level.';
  expect fails unit-tests 'src/wrong_style.c:11: write /** {@inheritdoc} */ on one line.';
  expect fails unit-tests 'src/wrong_style.c:13: write the * next to the name: char *name.';
  expect fails unit-tests 'src/wrong_style.c:14: put a space before the ( and the {.';
  expect fails unit-tests 'src/wrong_style.c:15: write a cast without a space: (int)value.';
  expect fails unit-tests 'src/wrong_style.c:17: leave out the cast of malloc, calloc and realloc.';
  expect fails unit-tests 'src/wrong_style.c:18: put a space before the ( and the {.';
  expect fails unit-tests 'src/wrong_style.c:21: put else on the line of the } before it.';
  expect fails unit-tests 'src/wrong_style.c:24: indent with spaces, not with a tab.';
  expect fails unit-tests 'src/wrong_style.c:24: give the struct, union or enum a name.';
  expect fails unit-tests 'src/wrong_style.c:25: remove the spaces at the end of the line.';
  expect fails unit-tests 'src/wrong_style.c:16: put the body between { and }, on lines of its own.';
  expect fails unit-tests 'src/wrong_style.c:29: put a space before the text of the comment.';
  expect fails unit-tests 'src/wrong_style.c:29: write the path whole, on the next line.';
  expect fails unit-tests 'src/wrong_style.c:36: put the { at the end of the line before it.';
  expect fails unit-tests 'src/wrong_style.c:37: put a space before the text of the comment.';
  expect fails unit-tests 'include/wrong_style.h:1: write /** on a line of its own, and the text under it.';
  expect fails unit-tests 'include/wrong_style.h:35: write // for a step or a note, and /** ... */ for the rest; never /* ... */.';
  expect fails unit-tests 'src/wrong_style.c:56: write /** on a line of its own, and the text under it.';
  expect fails unit-tests 'src/wrong_style.c:57: write */ on a line of its own.';
  expect fails unit-tests 'src/wrong_style.c:59: the field has no doc comment.';
  expect fails unit-tests 'src/wrong_style.c:64: the doc comment of the field says "@var ": write "@var int second.".';
  expect fails unit-tests 'src/wrong_style.c:66: write // for a step or a note, and /** ... */ for the rest; never /* ... */.';
  expect fails unit-tests 'src/wrong_style.c:67: write a list without spaces inside: {1, 2}.';
  expect fails unit-tests 'src/wrong_style.c:76: write the comment of a step with //.';
  expect fails unit-tests 'src/wrong_style.c:79: write // for a step or a note, and /** ... */ for the rest; never /* ... */.';
  expect fails unit-tests 'src/wrong_style.c:24: write a list without spaces inside: {1, 2}.';
  expect fails unit-tests 'include/wrong_style.h:5: the type has no doc comment.';
  expect fails unit-tests 'src/wrong_style.c:67: the variable has no doc comment.';
  expect fails unit-tests 'src/wrong_style.c:1: start the file with a block that has @file, its name, and @brief, a sentence about what stands in it.';
  expect fails unit-tests 'include/wrong_style.h:1: start the file with a block that has @file';
  expect fails unit-tests 'include/wrong_style.h:6: put an empty line above this comment, as between two fields.';
  expect fails unit-tests 'src/wrong_style.c:35: write the whole statement on one line.';
  expect fails unit-tests 'README.md: name src/wrong_style.c in the section "## How it is built", and say what it does.';
  expect_lines unit-tests 'wrong_style' 47;
}

# The forms that wrong-names.c doesn't have: macros and what follows a #, enums,
# types of other names, public functions, and the C blocks of a README. The whole
# report is compared, so a line too many counts as well.
case_more_names_written_another_way() {
  cp "$REPOSITORY_PATH/tests/data/more-wrong-names.h" include/more_wrong_names.h;
  cp "$REPOSITORY_PATH/tests/data/wrong-names.md" README.md;
  expect_report names.sh "$REPOSITORY_PATH/tests/data/more-wrong-names.txt" 'allowedName ALLOWED_VALUE allowed_macro nowhere' 'more most' include/more_wrong_names.h README.md;
}

# The same for the layout: what is right although it looks wrong, a text or a
# comment that looks like code, and a header with another guard.
case_more_code_written_another_way() {
  cp "$REPOSITORY_PATH/tests/data/more-wrong-style.c" src/more_wrong_style.c;
  cp "$REPOSITORY_PATH/tests/data/more-wrong-style.h" src/more_wrong_style.h;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/more-wrong-style.txt" src/more_wrong_style.c src/more_wrong_style.h;
}

# Small headers: one without a doc comment behind its @file, one that is empty, one
# in a folder of its own, which includes the one beside it, one that starts with
# two guards, one whose block doesn't name it, and one that is right, with its guard
# before the block.
case_the_layout_of_small_headers() {
  local block_message='start the file with a block that has @file, its name, and @brief, a sentence about what stands in it.';
  mkdir src/more;
  printf '%s\n' '/**' ' * @file one.h' ' */' 'static int one(void) {' '}' '#ifndef ONE_H' '#define ONE_H' '#endif // ONE_H' > src/one.h;
  printf '' > src/empty.h;
  printf '%s\n' '#ifndef BESIDE_H' '#define BESIDE_H' '#include "nested.h"' '#endif // BESIDE_H' > src/more/beside.h;
  printf '%s\n' '#ifndef NESTED_H' '#ifndef OTHER_H' '#include "one.h"' '#endif // NESTED_H' > src/more/nested.h;
  printf '%s\n' '/**' ' * @brief Hold nothing.' ' */' '#ifndef NAMELESS_H' '#define NAMELESS_H' '#endif // NAMELESS_H' > src/more/nameless.h;
  printf '%s\n' '#ifndef RIGHT_H' '#define RIGHT_H' '' '/**' ' * @file right.h' ' * @brief Hold nothing.' ' */' '' '#include <stdio.h>' '' '#endif // RIGHT_H' > src/more/right.h;
  printf '%s\n' 'src/one.h:3: put an empty line under the block that says what the file is.' "src/one.h:1: $block_message" 'src/one.h:4: the function has no doc comment.' 'src/one.h:6: put the include guard above all the code.' \
    "src/more/beside.h:1: $block_message" "src/more/nested.h:1: $block_message" 'src/more/nested.h:2: write #define NESTED_H under the #ifndef.' \
    "src/more/nested.h:3: write #include <one.h>: quotes are for the library's own headers." "src/more/nameless.h:1: $block_message" > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/one.h src/empty.h src/more/beside.h src/more/nested.h src/more/nameless.h src/more/right.h;
}

# The parts of a doc comment stand apart. A second @param stands directly under the text
# of the first one, which may have an empty line in it. A comment without a sentence gets
# only that message.
case_the_parts_of_a_doc_comment() {
  printf '%s\n' '/**' ' * @file parts.h' ' * @brief Hold two functions and a struct.' ' */' '' '#ifndef PARTS_H' '#define PARTS_H' '' \
    '/**' ' * Hold a number.' ' */' 'struct holder {' '' '  /**' '   * The number.' '   * @var int number.' '   */' '  int number;' '' '  /**' '   * Another one.' '   *' '   * @var int other.' '   */' '  int other;' '};' '' \
    '/**' ' * Add two numbers.' ' * @param int first' ' *   The first one.' ' * @param int second' ' *   The second one.' ' * @return int' ' *   The sum.' ' */' 'int add(int first, int second);' '' \
    '/**' ' * Subtract two numbers.' ' *' ' * @param int first' ' *   The first one.' ' *' ' *   It can be negative.' ' * @param int second' ' *   The second one.' ' *' ' * @return int' ' *   The difference.' ' */' 'int subtract(int first, int second);' '' \
    '/**' ' * @return int' ' *   A number.' ' */' 'int get_number(void);' '' '#endif // PARTS_H' > src/parts.h;
  {
    printf 'src/parts.h:%s: put an empty line of the comment above this one: a new part starts here.\n' 16 30 34;
    printf 'src/parts.h:55: start with what the function does, as an order: "Count the values", not "Counts".\n';
  } > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/parts.h;
}

# A CR at the end of a line is a space too many, and no part of a name.
case_the_line_ends_of_windows() {
  printf 'int first;\r\nint secondName;\r\n' > src/returns.c;
  printf '%s\n' 'src/returns.c:1: remove the spaces at the end of the line.' \
    'src/returns.c:1: start the file with a block that has @file, its name, and @brief, a sentence about what stands in it.' 'src/returns.c:1: the variable has no doc comment.' \
    'src/returns.c:2: remove the spaces at the end of the line.' 'src/returns.c:2: the variable has no doc comment.' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/returns.c;
  echo 'src/returns.c:2: secondName has capitals and small letters: write it in snake_case.' > "$CASE_PATH/expected.txt";
  expect_report names.sh "$CASE_PATH/expected.txt" '' '' src/returns.c;
}

# The whole report is compared here too. The file's last function is right.
case_statements_written_another_way() {
  local differences='';
  add_file wrong-statements.c src/wrong_statements.c;
  expect fails unit-tests 'the statements above do too much';
  differences=$(grep '^src/' "$CASE_PATH/unit-tests.log" | diff "$REPOSITORY_PATH/tests/data/wrong-statements.txt" -);
  if [ -n "$differences" ]; then
    report "the report on wrong-statements.c is another one: $differences";
  fi;
}

# The same for the forms that the first file doesn't have: each function and macro
# that the rules leave out, bodies without braces, a text that goes on over the
# end of its line, and what is allowed although it looks alike.
case_more_statements_written_another_way() {
  cp "$REPOSITORY_PATH/tests/data/more-wrong-statements.c" src/more_wrong_statements.c;
  expect_report statements.sh "$REPOSITORY_PATH/tests/data/more-wrong-statements.txt" src/more_wrong_statements.c;
}

# A struct that gets its values by their place: right in a test, wrong in the library.
case_a_struct_without_the_names_of_its_fields() {
  local folder='';
  for folder in src tests; do
    printf '%s\n' 'static const struct example_size smallest = {3, 4};' > "$folder/smallest.c";
  done;
  printf '%s\n' 'src/smallest.c:1: write the name of each field, such as {.size = 3}: two values that change places stay unseen without it.' > "$CASE_PATH/expected.txt";
  expect_report forms.sh "$CASE_PATH/expected.txt" src/smallest.c tests/smallest.c;
}

# Every form that has a plainer one, and beside them what looks like one and passes.
case_forms_that_have_a_plainer_one() {
  cp "$REPOSITORY_PATH/tests/data/wrong-forms.c" src/wrong_forms.c;
  expect_report forms.sh "$REPOSITORY_PATH/tests/data/wrong-forms.txt" src/wrong_forms.c;
}

# The empty line above a comment that starts a step, and where a comment needs none.
case_the_empty_lines_of_a_function() {
  cp "$REPOSITORY_PATH/tests/data/empty-lines.c" src/empty_lines.c;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/empty-lines.txt" src/empty_lines.c;
}

# A type, a variable, what a pointer points to, and a text: each of them has its brackets.
case_the_brackets_of_sizeof() {
  cp "$REPOSITORY_PATH/tests/data/brackets-of-sizeof.c" src/brackets_of_sizeof.c;
  expect_report forms.sh "$REPOSITORY_PATH/tests/data/brackets-of-sizeof.txt" src/brackets_of_sizeof.c;
}

# The C blocks of a README: in a list, with a bracket too few, and without an end. The first one
# is right, and needs no doc comments. The numbers are the lines of the README.
case_the_code_of_the_examples() {
  local script='';
  cp "$REPOSITORY_PATH/tests/data/examples.md" README.md;
  for script in style forms statements; do
    expect_report "$script.sh" "$REPOSITORY_PATH/tests/data/examples-$script.txt" README.md;
  done;
}

# The unit tests job lets each of the three scripts read the README.
case_an_example_in_another_form() {
  replace README.md '  free(text);' '  free( text);  // The text goes.';
  expect_failures 'unit-tests' 'README.md:33: write one space between the code and its note.';
  replace README.md '  free( text);  // The text goes.' $'  int is_long = text[0] == 0;\n  free(text);';
  expect fails unit-tests 'README.md:33: write parentheses around the comparison';
  replace README.md $'  int is_long = text[0] == 0;\n  free(text);' '  free(text); text = NULL;';
  expect fails unit-tests 'README.md:33: write one statement on each line.';
}

# The headers of an example: one too far down, one without a use, and a missing one.
case_the_headers_of_an_example() {
  replace README.md $'#include <stdlib.h>\n#include <example.h>' $'#include <ctype.h>\n#include <example.h>\n#include <stdlib.h>';
  replace README.md '  free(text);' $'  ptrdiff_t limit = 1;\n  if (limit == 0) {\n    return EXIT_FAILURE;\n  }\n  free(text);';
  expect fails linters 'a line #include has no use';
  expect_lines linters 'README.md:' 3;
  expect_lines linters 'README.md:23: remove this line' 1;
  expect_lines linters 'README.md:25: move this line up' 1;
  expect_lines linters 'README.md:34: include <stddef.h>' 1;
}

# A 1 or a 0 for a yes or no in a doc comment, beside the numbers that are right there, and the
# types of a pointer to a function with several parameters.
case_the_answers_in_a_comment() {
  cp "$REPOSITORY_PATH/tests/data/answers-in-comments.c" src/answers_in_comments.c;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/answers-in-comments.txt" src/answers_in_comments.c;
  cp "$REPOSITORY_PATH/tests/data/mistakes/example-with-a-number-for-a-yes.md" README.md;
  echo 'README.md:13: the text about "@return bool" has a 1 or a 0 for a yes or no: write "true when ...; otherwise false".' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" README.md;
}

# A note behind code, a comparison that is kept, a list over several lines, a suffix, and
# the empty lines at both ends of a file.
case_the_habits_of_a_line() {
  cp "$REPOSITORY_PATH/tests/data/habits-of-a-line.c" src/habits_of_a_line.c;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/habits-of-a-line-style.txt" src/habits_of_a_line.c;
  expect_report forms.sh "$REPOSITORY_PATH/tests/data/habits-of-a-line-forms.txt" src/habits_of_a_line.c;
}

# The rules for what a reader had to see before: a file for each script, with right
# code beside the wrong. Two of them have a header, where other rules hold.
case_what_only_a_reader_saw_before() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local file='';
  for file in "$data_path/rules-for-"*.[ch]; do
    file=${file##*/};
    cp "$data_path/$file" "src/${file//-/_}";
  done;
  expect_report style.sh "$data_path/rules-for-comments.txt" src/rules_for_comments.c src/rules_for_comments.h;
  expect_report statements.sh "$data_path/rules-for-statements.txt" src/rules_for_statements.c src/rules_for_statements.h;
  expect_report forms.sh "$data_path/rules-for-forms.txt" src/rules_for_forms.c;
  expect_report names.sh "$data_path/rules-for-names.txt" '' '' src/rules_for_names.c;
}

# A test may have a variable that keeps its value from one call to the next.
case_a_static_variable_in_a_test() {
  printf 'void count_calls(void) {\n  static int calls = 0;\n  calls++;\n}\n' > tests/calls.c;
  cp tests/calls.c src/calls.c;
  if ! "$REPOSITORY_PATH/scripts/statements.sh" tests/calls.c > "$CASE_PATH/report.log" 2>&1; then
    report "statements.sh refuses a static variable in a test: $(cat "$CASE_PATH/report.log")";
  fi;
  printf '%s\n' 'src/calls.c:2: leave out the static, or make the variable const: it keeps its value from one call to the next.' > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" src/calls.c;
}

# Function to write a C file with one function of some lines of code.
#
# Arguments:
#   $1 - The file, from the library's folder.
#   $2 - The function's name.
#   $3 - The number of lines.
#
# Usage:
#   write_long_function src/long.c example_long 21;
write_long_function() {
  local file=$1;
  local name=$2;
  local line_count=$3;
  local number=0;
  {
    printf '/** {@inheritdoc} */\nint %s(int value) {\n  int sum = value;\n' "$name";
    for ((number = 3; number <= line_count; number++)); do
      printf '  sum += %s;\n' "$number";
    done;
    printf '  return sum;\n}\n';
  } >> "$file";
}

# Function to add a function that is only a list to a file: a switch with a sentence for each
# status, and one for every other number.
#
# Arguments:
#   $1 - The file, from the library's folder.
#   $2 - The function's name.
#   $3 - The number of statuses. The function has four lines of code more than twice this number.
#   $4 - A command of sed that changes it; may be left out.
#
# Usage:
#   write_list_function src/list.c example_list 20 's/return "the status 3";/return find_text(3);/';
write_list_function() {
  local file=$1;
  local name=$2;
  local status_count=$3;
  local change=${4:-};
  local number=0;
  {
    printf '/** {@inheritdoc} */\nconst char *%s(int status) {\n  switch (status) {\n' "$name";
    for ((number = 1; number <= status_count; number++)); do
      printf '    case %s:\n      return "the status %s";\n' "$number" "$number";
    done;
    printf '    default:\n      return "an unknown status";\n  }\n}\n';
  } | sed "$change" >> "$file";
}

# A function that is only a list doesn't count for the limit of the library: a switch whose cases
# have one return each, with a text or a constant. It keeps the limit of 50, and counts as any
# other function as soon as it has something else.
case_a_function_that_is_only_a_list() {
  local lines='lines of code; split it, at most';
  start_file src/list.c;
  write_list_function src/list.c example_list 20;
  # 23 statuses are 50 lines.
  write_list_function src/list.c example_longest_list 23;
  write_list_function src/list.c example_other_answers 6 's/"the status 1"/-1/; s/"the status 2"/EXAMPLE_NAME/; s/"the status 3"/\x27c\x27/; s/"the status 4"/"a" "b"/; s/"the status 5"/7/; s/"the status 6"/true/; s/case 6:/case 6: case EXAMPLE_NAME:/';
  write_list_function src/list.c example_too_long_list 24;
  write_list_function src/list.c example_call 20 's/return "the status 3";/return example_list(3);/';
  write_list_function src/list.c example_macro 20 's/return "the status 3";/return EXAMPLE_TEXT(3);/';
  write_list_function src/list.c example_sum 20 's/return "the status 3";/return -1 + 2;/';
  write_list_function src/list.c example_variable 20 's/return "the status 3";/return text;/';
  write_list_function src/list.c example_negative_name 20 's/return "the status 3";/return -EXAMPLE_NAME;/';
  write_list_function src/list.c example_other_sign 20 's/return "the status 3";/return ~1;/';
  write_list_function src/list.c example_step 20 's/^      return "the status 3";/      count++;\n      return "the status 3";/';
  write_list_function src/list.c example_line_before 20 's/^  switch (status) {$/  int number = status;\n  switch (number) {/';
  write_list_function src/list.c example_line_behind 20 's/^  }$/  }\n  return "nothing";/';
  write_list_function src/list.c example_if 20 's/^      return "the status 3";/      if (status > 3) {\n        return "more";\n      }\n      return "the status 3";/';
  # The same lines in an if are no list.
  write_list_function src/list.c example_no_switch 20 's/^  switch (status) {$/  if (status > 0) {/';
  printf '%s\n' \
    "src/list.c:126: example_too_long_list() has 52 $lines 50." \
    "src/list.c:181: example_call() has 44 $lines 10." \
    "src/list.c:228: example_macro() has 44 $lines 10." \
    "src/list.c:275: example_sum() has 44 $lines 10." \
    "src/list.c:322: example_variable() has 44 $lines 10." \
    "src/list.c:369: example_negative_name() has 44 $lines 10." \
    "src/list.c:416: example_other_sign() has 44 $lines 10." \
    "src/list.c:463: example_step() has 45 $lines 10." \
    "src/list.c:511: example_line_before() has 45 $lines 10." \
    "src/list.c:559: example_line_behind() has 45 $lines 10." \
    "src/list.c:607: example_if() has 47 $lines 10." \
    "src/list.c:657: example_no_switch() has 44 $lines 10." \
    > "$CASE_PATH/expected.txt";
  LONGEST_FUNCTION=10 expect_report statements.sh "$CASE_PATH/expected.txt" src/list.c;
  # In the tests, each function has the limit of 50 anyway.
  cp src/list.c tests/list.c;
  echo "tests/list.c:126: example_too_long_list() has 52 $lines 50." > "$CASE_PATH/expected.txt";
  LONGEST_FUNCTION=10 expect_report statements.sh "$CASE_PATH/expected.txt" tests/list.c;
}

# Function to check what statements.sh says about the statuses of a header.
#
# Arguments:
#   $1 - The header, from the library's folder.
#   $2 - The enums that library.conf names as statuses without an _OK.
#   $3... - The lines it reports, without the file. None when it has to pass.
#
# Usage:
#   expect_statuses include/example_status_codes.h '' '8: enum example_status starts with EXAMPLE_FAILED';
expect_statuses() {
  local header=$1;
  local enums_without_ok=$2;
  shift 2;
  if [ "$#" -eq 0 ]; then
    STATUS_HEADER=example_status_codes.h ENUMS_WITHOUT_OK="$enums_without_ok" expect_no_report statements.sh "$header";
    return;
  fi;
  printf "$header:%s\\n" "$@" > "$CASE_PATH/expected.txt";
  STATUS_HEADER=example_status_codes.h ENUMS_WITHOUT_OK="$enums_without_ok" expect_report statements.sh "$CASE_PATH/expected.txt" "$header";
}

# A status of the library stands in the header of the statuses, and starts with its _OK = 0.
# library.conf names the header when it has another name, and each status without an _OK.
case_the_header_of_the_statuses() {
  local header=include/example_status_codes.h;
  local rule='the first value of a status says that it worked, and has its number, as in CSV_OK = 0. When every answer is a good one, name the enum in STATUS_WITHOUT_OK, in library.conf.';
  local place='is a status: define it in include/example_status_codes.h, where a caller finds every answer of the library.';
  local setting='STATUS_WITHOUT_OK="example_find_status: none and one are both good answers"';
  local value='';
  drop_license;
  add_file statuses.h "$header";
  echo "$setting" >> .github/library.conf;
  expect passes unit-tests;
  expect_statuses "$header" example_find_status;

  # Where a status stands. In src/ and in the tests, an enum is no status of the library.
  for value in include/answers.h src/answers.h tests/answers.h; do
    cp "$header" "$value";
  done;
  expect_statuses include/answers.h example_find_status "12: enum example_status $place" "28: enum example_find_status $place";
  expect_statuses src/answers.h '';
  expect_statuses tests/answers.h '';
  rm src/answers.h tests/answers.h;
  # By itself the script knows no header, and still the first value.
  ENUMS_WITHOUT_OK=example_find_status expect_no_report statements.sh include/answers.h;
  echo "include/answers.h:28: enum example_find_status starts with EXAMPLE_NOT_FOUND: $rule" > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" include/answers.h;
  rm include/answers.h;
  # A header that uses a status defines none, and a struct is no status.
  start_file include/uses.h;
  printf '%s\n' '/** {@inheritdoc} */' 'enum example_status example_check(enum example_find_status found);' '' '/** A struct. */' 'struct example_file_status {' '  enum example_status last;' '};' >> include/uses.h;
  expect_statuses include/uses.h '';
  rm include/uses.h;

  # The first value.
  expect_statuses "$header" '' "28: enum example_find_status starts with EXAMPLE_NOT_FOUND: $rule";
  expect_statuses "$header" 'an_example_find_status' "28: enum example_find_status starts with EXAMPLE_NOT_FOUND: $rule";
  expect_statuses "$header" 'example_status example_find_status' '12: enum example_status starts with EXAMPLE_OK = 0: take it out of STATUS_WITHOUT_OK, in library.conf.';
  for value in 'EXAMPLE_OK,' 'EXAMPLE_OK = 1,' 'EXAMPLE_OKAY = 0,' 'EXAMPLE_OK_NOW = 0,' 'EXAMPLE_LOOK = 0,' 'EXAMPLE_FAILED = 0,'; do
    sed "s/^  EXAMPLE_OK = 0,$/  $value/" "$header" > include/answers_status_codes.h;
    printf -v value 'include/answers_status_codes.h:12: enum example_status starts with %s: %s' "${value%%[ ,]*}" "$rule";
    echo "$value" > "$CASE_PATH/expected.txt";
    STATUS_HEADER=answers_status_codes.h ENUMS_WITHOUT_OK=example_find_status expect_report statements.sh "$CASE_PATH/expected.txt" include/answers_status_codes.h;
  done;
  rm include/answers_status_codes.h;

  # The settings.
  sed -i '/^STATUS_WITHOUT_OK=/d' .github/library.conf;
  expect fails unit-tests "$header:28: enum example_find_status starts with EXAMPLE_NOT_FOUND: $rule";
  echo 'STATUS_WITHOUT_OK="example_find_status: none and one are both good answers; example_status: it has an _OK"' >> .github/library.conf;
  expect fails unit-tests "$header:12: enum example_status starts with EXAMPLE_OK = 0: take it out of STATUS_WITHOUT_OK, in library.conf.";
  # An entry for an enum that isn't there, for the start of a name, and for an enum that is no status.
  for value in example_gone_status example_find example_status_kind; do
    sed -i "s/^STATUS_WITHOUT_OK=.*/${setting%\"}; $value: nobody gives it any more\"/" .github/library.conf;
    expect fails unit-tests "library.conf: STATUS_WITHOUT_OK holds $value, which is no status of $header.";
  done;
  sed -i 's/^STATUS_WITHOUT_OK=.*/STATUS_WITHOUT_OK="example_find_status: yes"/' .github/library.conf;
  expect fails unit-tests 'library.conf: STATUS_WITHOUT_OK must hold the reason why example_find_status has no _OK.';
  sed -i 's/^STATUS_WITHOUT_OK=.*/STATUS_WITHOUT_OK="example_find_status"/' .github/library.conf;
  expect fails unit-tests "library.conf: STATUS_WITHOUT_OK can't have the entry \"example_find_status\". Write a name and its reason, such as \"csv_record_status: a record and the end are both good answers\", and \"; \" between two of them.";
  sed -i "s/^STATUS_WITHOUT_OK=.*/$setting/" .github/library.conf;

  # A header with another name.
  mv "$header" include/sample_status_codes.h;
  sed -i 's/@file example_status_codes.h/@file sample_status_codes.h/; s/EXAMPLE_STATUS_CODES_H/SAMPLE_STATUS_CODES_H/' include/sample_status_codes.h;
  expect fails unit-tests "include/sample_status_codes.h:12: enum example_status $place";
  echo 'STATUS_HEADER="sample_status_codes.h"' >> .github/library.conf;
  expect passes unit-tests;
  for value in statuses.h Sample_status_codes.h include/sample_status_codes.h sample_status_codes.c 'sample_status_codes.h ' _status_codes.h; do
    sed -i "s|^STATUS_HEADER=.*|STATUS_HEADER=\"$value\"|" .github/library.conf;
    expect fails unit-tests 'library.conf: STATUS_HEADER must hold the header of include/ with the library'"'"'s statuses, such as "state_machine_status_codes.h".';
  done;
}

# A public function whose name ends in _destroy takes the address of the caller's pointer first. A
# function of another name, a call, and a function of src/ or of the tests are left alone. The line
# of the README changes the plain calls.
case_a_function_that_ends_the_life_of_an_object() {
  local rule='ends the life of an object: take the address of the caller'"'"'s pointer first, as in "void matrix_destroy(struct matrix **matrix)", and set that pointer to NULL. Then a second call does nothing, and no variable keeps the address of memory that is gone.';
  local change='';
  start_file include/things.h;
  printf '%s\n' '/** {@inheritdoc} */' 'void example_thing_destroy(struct example_thing **thing);' '' \
    '/** {@inheritdoc} */' 'void example_pair_destroy(struct example_pair **pair, bool is_deep);' '' \
    '/** {@inheritdoc} */' 'void example_thing_release(struct example_thing *thing);' '' \
    '/** {@inheritdoc} */' 'void example_destroy_all(struct example_thing *thing);' '' \
    '/** {@inheritdoc} */' 'void example_nodestroy(struct example_thing *thing);' '' \
    '/** {@inheritdoc} */' 'static inline void example_thing_reset(struct example_thing *thing) {' '  example_old_destroy(thing);' '}' '' \
    '/** {@inheritdoc} */' 'bool example_probe_destroy(struct example_thing **thing);' '' \
    '/** {@inheritdoc} */' 'static inline bool example_pair_reset(struct example_pair *pair) {' '  return example_probe_destroy(&pair->thing);' '}' '' \
    '/** A field is no function. */' 'struct example_hooks {' '  example_hook_function *on_destroy;' '};' >> include/things.h;
  expect_no_report statements.sh include/things.h;
  printf '%s\n' '' '/** {@inheritdoc} */' 'void example_old_destroy(struct example_thing *thing);' '' \
    '/** {@inheritdoc} */' 'void example_value_destroy(struct example_thing thing);' '' \
    '/** {@inheritdoc} */' 'void example_late_destroy(bool is_deep, struct example_thing **thing);' '' \
    '/** {@inheritdoc} */' 'void example_whole_destroy(void);' '' \
    '/** {@inheritdoc} */' 'void example_fixed_destroy(struct example_thing *const thing);' '' \
    '/** {@inheritdoc} */' 'void example_twice_fixed_destroy(struct example_thing **const thing);' '' \
    '/** {@inheritdoc} */' 'struct example_thing *example_next_destroy(struct example_thing *thing, struct example_thing **next);' >> include/things.h;
  printf "include/things.h:%s() $rule\\n" '40: example_old_destroy' '43: example_value_destroy' '46: example_late_destroy' '49: example_whole_destroy' '52: example_fixed_destroy' '55: example_twice_fixed_destroy' '58: example_next_destroy' > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" include/things.h;
  cp include/things.h src/things.h;
  cp include/things.h tests/things.h;
  expect_no_report statements.sh src/things.h tests/things.h;
  rm include/things.h src/things.h tests/things.h;

  # The line of the README, on calls of each kind.
  change=$(sed -n "s/^sed -i -E '\\(.*_destroy.*\\)' src.*/\\1/p" "$REPOSITORY_PATH/README.md");
  printf '%s\n' 'matrix_destroy(matrix);' '  vector_destroy(model->cell.weights); lstm_cell_destroy(cell);' 'matrix_destroy(NULL);' 'matrix_destroy(&matrix);' \
    'matrix_destroy(rows[2]);' 'matrix_destroy(find_matrix(model));' 'void matrix_destroy(struct matrix *matrix);' 'matrix_destroyed(matrix);' > "$CASE_PATH/calls.c";
  printf '%s\n' 'matrix_destroy(&matrix);' '  vector_destroy(&model->cell.weights); lstm_cell_destroy(&cell);' 'matrix_destroy(NULL);' 'matrix_destroy(&matrix);' \
    'matrix_destroy(rows[2]);' 'matrix_destroy(find_matrix(model));' 'void matrix_destroy(struct matrix *matrix);' 'matrix_destroyed(matrix);' > "$CASE_PATH/wanted.c";
  sed -i -E "$change" "$CASE_PATH/calls.c";
  if [[ -z "$change" ]] || ! diff "$CASE_PATH/wanted.c" "$CASE_PATH/calls.c" > "$CASE_PATH/calls.txt"; then
    report "the line of the README changes the calls another way: $(< "$CASE_PATH/calls.txt")";
  fi;
}

# A library can set a smaller limit for the length of its functions, and no larger
# one. The tests keep the limit of 50.
case_the_longest_function() {
  local number='';
  start_file src/long.c;
  start_file tests/long.c;
  write_long_function src/long.c example_long 20;
  write_long_function src/long.c example_longer 21;
  write_long_function tests/long.c example_long_test 50;
  write_long_function tests/long.c example_longer_test 51;
  printf '%s\n' 'tests/long.c:60: example_longer_test() has 51 lines of code; split it, at most 50.' > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" src/long.c tests/long.c;
  rm tests/long.c;
  echo 'LONGEST_FUNCTION="20"' >> .github/library.conf;
  expect fails unit-tests 'src/long.c:30: example_longer() has 21 lines of code; split it, at most 20.';
  expect_lines unit-tests 'lines of code; split it' 1;
  for number in 0 51 100 020 twenty ''; do
    sed -i "s/^LONGEST_FUNCTION=.*/LONGEST_FUNCTION=\"$number\"/" .github/library.conf;
    expect fails unit-tests 'LONGEST_FUNCTION must hold a number from 1 to 50.';
  done;
}

# gcc 14 refuses the warning about a 0 for NULL in C. The library still compiles, and
# with a newer gcc the 0 is found.
case_a_compiler_without_the_warning_for_null() {
  local compiler=${CC:-gcc};
  printf '%s\n' '#!/bin/bash' 'if [[ " $* " == *" -Wzero-as-null-pointer-constant "* ]]; then' \
    '  echo "cc1: error: this option is valid for C++ but not for C" >&2;' '  exit 1;' 'fi;' "exec $compiler \"\$@\";" > "$CASE_PATH/older-gcc";
  chmod +x "$CASE_PATH/older-gcc";
  sed 's/== NULL/== 0/' src/example.c > "$CASE_PATH/example.c";
  if cmp -s src/example.c "$CASE_PATH/example.c"; then
    report 'the example compares nothing with NULL.';
  fi;
  cp "$CASE_PATH/example.c" src/example.c;
  CC="$CASE_PATH/older-gcc" expect passes unit-tests;
  expect fails unit-tests 'zero-as-null-pointer-constant';
}

# A file with a bracket on its own gets that message alone, and the next file its
# own ones. An enum without a name still holds a list.
case_forms_that_brackets_break() {
  printf 'int first(void) {\n  if (second) {\n    a = b = 3;\n' > src/open_brackets.c;
  printf 'enum {\n  FIRST = 1,\n  SECOND = 2,\n};\nint third, fourth;\n' > src/enum.c;
  printf '%s\n' 'src/open_brackets.c:1: a bracket has no partner; each branch of an #if must have both.' \
    'src/enum.c:5: declare one variable in each statement.' > "$CASE_PATH/expected.txt";
  expect_report forms.sh "$CASE_PATH/expected.txt" src/open_brackets.c src/enum.c;
}

# The job runs that check too: a loop says in its head when it ends.
case_a_loop_that_is_always_true() {
  local message='write the condition into the head of the loop, so that a reader sees there when it ends.';
  drop_license;
  add_file endless-loop.c src/endless_loop.c;
  expect fails unit-tests "$message";
  replace src/endless_loop.c 'for (;;)' 'while (1)';
  expect fails unit-tests "$message";
  replace src/endless_loop.c $'  while (1) {\n    count++;\n    if (count >= number) {\n      return count;\n    }\n  }' $'  while (count < number) {\n    count++;\n  }\n  return count;';
  expect passes unit-tests;
}

# The star of a result stands at its type, and each other one at its name. The files
# have both, in functions, in pointers to functions and in types.
case_the_star_of_a_result() {
  cp "$REPOSITORY_PATH/tests/data/stars.c" "$REPOSITORY_PATH/tests/data/stars.h" src/;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/stars.txt" src/stars.c src/stars.h;
  rm src/stars.c src/stars.h;
  replace src/example.c 'char* example_repeat(' 'char *example_repeat(';
  expect fails unit-tests 'write the * of a result next to its type: char* name(...).';
}

# What the files of src/ share has _internal_ in its name, and nothing else has it. A
# static function of a .c file doesn't have the library's prefix either.
case_the_functions_that_files_share() {
  local data_path="$REPOSITORY_PATH/tests/data";
  cp "$data_path/shared-functions.c" src/shared_functions.c;
  cp "$data_path/shared-functions.h" src/shared_functions.h;
  cp "$data_path/shared-functions.h" include/shared_functions.h;
  expect_report names.sh "$data_path/shared-functions.txt" '' 'word more' src/shared_functions.c src/shared_functions.h include/shared_functions.h;
  # A library without src/ has them in its headers. The word stands behind the prefix there too.
  expect_report names.sh "$data_path/shared-functions-of-headers.txt" '' 'word more' include/shared_functions.h;
  # Without a prefix, nobody can say where the word belongs, or what a static function leaves out.
  printf 'int shared_read(int count);\n' > src/shared.h;
  printf 'static int shared_count(int count);\n' > src/shared.c;
  if ! "$REPOSITORY_PATH/scripts/names.sh" '' '' src/shared.h src/shared.c > "$CASE_PATH/report.log" 2>&1; then
    report "names.sh asks for a prefix in a library without one.";
  fi;
}

# The type of a pointer to a function that stands in two places needs a name.
case_a_pointer_to_a_function_in_two_places() {
  local start='int example_add(int first, int second, int *sum) {';
  cp "$REPOSITORY_PATH/tests/data/function-pointers.c" src/function_pointers.c;
  cp "$REPOSITORY_PATH/tests/data/function-pointers.h" src/function_pointers.h;
  expect_report signatures.sh "$REPOSITORY_PATH/tests/data/function-pointers.txt" src/function_pointers.c src/function_pointers.h;
  rm src/function_pointers.c src/function_pointers.h;
  replace src/example.c "$start" "$start"$'\n  int (*calculate)(int first, int second, int *sum) = example_add;\n  if (first == 123456) {\n    return calculate(1, second, sum);\n  }';
  expect passes unit-tests;
  replace src/example.c '  if (first == 123456) {' $'  int (*other)(int, int, int *) = calculate;\n  if (first == 123456 && other != NULL) {';
  expect fails unit-tests 'has the same pointer to a function as';
}

# The context of a callback stands at its end, in a type, a field and a parameter.
case_a_callback_whose_context_is_not_the_last() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local type=$'/**\n * Do a part of the work.\n */\ntypedef bool (*example_job_function)(void *context, size_t item);\n\n#endif // EXAMPLE_H';
  cp "$data_path/callbacks.h" include/callbacks.h;
  LIBRARY_NAME=libexample expect_report headers.sh "$data_path/callbacks.txt" none.md include/callbacks.h include/example.h;
  rm include/callbacks.h;

  # The job says it too.
  replace include/example.h '#include <stddef.h>' $'#include <stdbool.h>\n#include <stddef.h>';
  replace include/example.h '#endif // EXAMPLE_H' "$type";
  expect fails unit-tests 'write context as the last parameter of example_job_function: it stands there in every callback.';
  expect_lines unit-tests "a program doesn't find in the headers or in the README what is named above" 1;
  replace include/example.h '(void *context, size_t item)' '(size_t item, void *context)';
  expect passes unit-tests;
}

# Each function of a header stands in the README with its whole name, or under the start that it
# shares with others. What is no function doesn't have to.
case_a_function_that_the_readme_does_not_name() {
  local data_path="$REPOSITORY_PATH/tests/data";
  mv README.md example.md;
  cp "$data_path/functions-in-the-readme.h" include/words.h;
  cp "$data_path/functions-in-the-readme.md" README.md;
  FUNCTION_PREFIXES='example word' HEADER_WITHOUT_THREADS='says nothing in this case' expect_report headers.sh "$data_path/functions-in-the-readme.txt" README.md include/words.h;
  mv example.md README.md;

  # A bracket without its partner is named by another script, and a file that isn't there by this one.
  echo 'int word_open(int (*visit)(void *context, int first);' > include/words.h;
  LIBRARY_NAME=libexample expect_no_report headers.sh README.md include/words.h include/example.h;
  LIBRARY_NAME=libexample expect_reason 'cannot read include/none.h' headers.sh README.md include/none.h include/example.h;
  LIBRARY_NAME=libnone expect_reason 'cannot read include/none.h' headers.sh README.md include/none.h include/example.h;
  rm include/words.h;

  # The job says it too. The start of every name is no group. Without a README, it has nothing to
  # compare.
  sed -i 's/`example_add()`/Its second function, with `example_` in its name too,/; s/example_add(2, 3, &sum)/0/' README.md;
  expect fails unit-tests 'include/example.h:56: name example_add() in README.md, in full: nobody who searches there finds it.';
  rm README.md;
  expect passes unit-tests;
}

# Function to check what the script says about the headers of a case, when the main one or none has
# a word about threads.
#
# Arguments:
#   $1    - "said" or "missing".
#   $2    - The first line of the comment that the message names; 0 without one.
#   $3... - The headers, the one with that comment first.
#
# Usage:
#   expect_threads missing 1 include/word.h;
expect_threads() {
  local expected=$1;
  local line=$2;
  shift 2;
  if [ "$expected" = 'said' ]; then
    expect_no_report headers.sh none.md "$@";
    return;
  fi;
  echo "$1:$line: say in this comment what two threads may do at the same time, such as \"Several threads can call every function at the same time.\": nobody can see it in the code." > "$CASE_PATH/expected.txt";
  expect_report headers.sh "$CASE_PATH/expected.txt" none.md "$@";
}

# The main header says what two threads may do, in the comment that says what the file is.
case_a_main_header_without_a_word_about_threads() {
  local sentence='';
  local library='';
  local setting='HEADER_WITHOUT_THREADS="it has no function, and each name in it is a number"';
  export LIBRARY_NAME=libword;
  for sentence in 'Two threads can use it.' 'Threads share nothing.' 'It is thread-safe.' 'One list for each thread' '(thread)'; do
    printf '%s\n' '/*' ' * The license.' ' */' '' '/**' ' * @file word.h' ' *' " * $sentence" ' */' > include/word.h;
    expect_threads said 0 include/word.h;
  done;
  for sentence in 'It is threadbare.' 'It calls word_threads().' 'It sews with a threads2.' 'It has 2threads.' 'It has no multithreads.'; do
    printf '%s\n' '/*' ' * Two threads in the license.' ' */' '' '/**' ' * @file word.h' ' *' " * $sentence" ' */' '/** Two threads in another comment. */' > include/word.h;
    expect_threads missing 5 include/word.h;
  done;

  # Without the comment itself, it is the first line. style.sh asks for the comment.
  echo '/** Two threads. */' > include/word.h;
  expect_threads missing 1 include/word.h;

  # Another header can't say it for the main one, whose name can have a _ at another place. In a
  # library without a main header, any header can.
  printf '%s\n' '/**' ' * @file word_list.h' ' *' ' * Two threads can share a list.' ' */' > include/word_list.h;
  expect_threads missing 1 include/word.h include/word_list.h;
  mv include/word.h include/wor_d.h;
  expect_threads missing 1 include/wor_d.h include/word_list.h;
  printf '%s\n' '' '/**' ' * @file no_header.h' ' */' > include/no_header.h;
  for library in libwords libwor; do
    LIBRARY_NAME=$library expect_threads said 0 include/wor_d.h include/word_list.h;
    LIBRARY_NAME=$library expect_threads said 0 include/word_list.h include/wor_d.h;
    LIBRARY_NAME=$library expect_threads missing 1 include/wor_d.h include/no_header.h;
  done;
  LIBRARY_NAME=libw_ord expect_threads missing 1 include/wor_d.h include/word_list.h;
  rm include/wor_d.h include/no_header.h;
  expect_no_report headers.sh none.md;

  # The job says it too, and a library can give a reason, as long as it needs one.
  unset LIBRARY_NAME;
  mv include/word_list.h "$CASE_PATH/word_list.h";
  expect passes unit-tests;
  echo "$setting" >> .github/library.conf;
  expect fails unit-tests 'library.conf: remove HEADER_WITHOUT_THREADS: include/example.h says something about threads.';
  replace include/example.h 'several threads can' 'everybody can';
  expect passes unit-tests;
  sed -i 's/^HEADER_WITHOUT_THREADS=.*/HEADER_WITHOUT_THREADS="no reason"/' .github/library.conf;
  expect_failures "$CHECKS" 'library.conf: HEADER_WITHOUT_THREADS must hold the reason why the main header says nothing about threads.';
  sed -i '/^HEADER_WITHOUT_THREADS=/d' .github/library.conf;
  mv "$CASE_PATH/word_list.h" include/word_list.h;
  expect fails unit-tests 'include/example.h:16: say in this comment what two threads may do at the same time';
}

# Function to copy the headers with functions for three types into the library, with the
# list of what differs on purpose.
#
# Usage:
#   add_three_types;
add_three_types() {
  local data_path="$REPOSITORY_PATH/tests/data";
  cp "$data_path/three-types.h" include/three_types.h;
  cp "$data_path/three-types-bounds.h" include/bounds.h;
  cp "$data_path/three-types.txt" .github/types.txt;
}

# Function to compare what types.sh reports with the differences there are.
#
# Arguments:
#   $1... - Each difference: the number of its line, and what the list would say of it.
#
# Usage:
#   expect_differences '105: example_halff | return 0.25F * x; | return 0.5F * x;';
expect_differences() {
  {
    echo "What differs from the function for double, and .github/types.txt doesn't name. Each line says what the function has, and what it should have:";
    printf '  include/three_types.h:%s\n' "$@";
  } > "$CASE_PATH/expected.txt";
  expect_report types.sh "$CASE_PATH/expected.txt" .github/types.txt include/three_types.h;
}

# Function to change the header with the functions for three types, and to compare what
# types.sh reports.
#
# Arguments:
#   $1 - What the header holds once.
#   $2 - What stands there instead.
#   $3... - The differences (see expect_differences).
#
# Usage:
#   expect_planted 'return 0.5F * x;' 'return 0.25F * x;' '105: example_halff | return 0.25F * x; | return 0.5F * x;';
expect_planted() {
  local old_text=$1;
  local new_text=$2;
  shift 2;
  add_three_types;
  replace include/three_types.h "$old_text" "$new_text";
  expect_differences "$@";
}

# The same function for double, float and long double, with everything that is written in
# another way for each type, and functions that only look like one of them.
case_the_functions_for_three_types() {
  local sum_differences=(
    '235: example_sumf | A float would lose too much. | nothing'
    '236: example_sumf | double sum = 0.0; | float sum = 0.0F;'
    '238: example_sumf | sum += (double)values[i]; | sum += values[i];'
    '240: example_sumf | return (float)sum; | return sum;'
  );
  drop_license;
  add_three_types;
  name_functions example_count example_curve{,f,l} example_half{,f,l} example_is_near{,f,l} example_shel{,f} example_sum{,f,l} example_tenth{,f};
  expect_no_report types.sh .github/types.txt include/bounds.h include/example.h include/three_types.h;
  expect passes unit-tests;
  rm .github/types.txt;
  expect_no_report types.sh .github/types.txt include/bounds.h include/example.h;
  expect_differences "${sum_differences[@]}";
  expect fails unit-tests '  include/three_types.h:236: example_sumf | double sum = 0.0; | float sum = 0.0F;';
  expect_reason 'cannot read include/none.h' types.sh .github/types.txt include/none.h;
}

# A mistake in one of the three functions.
case_a_mistake_in_one_type() {
  # Another number, another sign, and a number of the wrong type.
  expect_planted 'return 0.5F * x;' 'return 0.25F * x;' '105: example_halff | return 0.25F * x; | return 0.5F * x;';
  expect_planted '= expl(-half);' '= expl(half);' '196: example_curvel | long double value = expl(half); | long double value = expl(-half);';
  expect_planted 'return 0.5L * x;' 'return 0.5 * x;' '118: example_halfl | return 0.5 * x; | return 0.5L * x;';
  expect_planted '= 0x1p-3F;' '= 0x1p-3;' '168: example_curvef | float floor = 0x1p-3; // It is 0.125 here. | float floor = 0x1p-3F; // It is 0.125 here.';
  expect_planted 'x, 1e2L)' 'x, 1e2)' '188: example_curvel | if (isnan(x) || !example_is_nearl(x, 1e2)) { | if (isnan(x) || !example_is_nearl(x, 1e2L)) {';

  # A function for double, and a double.
  expect_planted '= expl(' '= exp(' '196: example_curvel | long double value = exp(-half); | long double value = expl(-half);';
  expect_planted '= example_halfl(' '= example_half(' '195: example_curvel | long double half = example_half(size); | long double half = example_halfl(size);';
  expect_planted 'long double value = ' 'double value = ' '196: example_curvel | double value = expl(-half); | long double value = expl(-half);';
  expect_planted 'return HUGE_VALF;' 'return HUGE_VAL;' '161: example_curvef | return HUGE_VAL; | return HUGE_VALF;';

  # The comments.
  expect_planted 'up to FLT_MAX.' 'up to DBL_MAX.' '98: example_halff | @param float x The number, up to DBL_MAX. | @param float x The number, up to FLT_MAX.';
  expect_planted 'that example_is_nearf() refuses' 'that example_is_near() refuses' '151: example_curvef | The floats that example_is_near() refuses give an infinity. | The floats that example_is_nearf() refuses give an infinity.';
  expect_planted $'It is never\n  // 0.' $'It is often\n  // 0.' '192: example_curvel | It is often 0. | It is never 0.';

  expect_planted $' *   The values.\n * @param size_t count\n *   How many there are.\n *\n * @return float' $' *   The values.\n * @param size_t number\n *   How many there are.\n *\n * @return float' '228: example_sumf | @param size_t number How many there are. | @param size_t count How many there are.';

  # A line too much, one that is missing, and an empty one, which is no difference.
  expect_planted $'float value = expf(-half);\n' $'float value = expf(-half);\n\n  value += 1.0F;\n' '169: example_curvef | value += 1.0F; | nothing';
  expect_planted $'  long double size = fabsl(x);\n' '' '194: example_curvel | nothing | long double size = fabsl(x);';
  expect_planted $'  long double sum = 0.0L;\n' $'  // It starts at 0.\n  long double sum = 1.0L;\n' '255: example_suml | It starts at 0. | nothing' '256: example_suml | long double sum = 1.0L; | long double sum = 0.0L;';

  # A mistake in the one for double is a difference of both others.
  expect_planted 'double value = exp(-half);' 'double value = exp(half);' '167: example_curvef | float value = expf(-half); | float value = expf(half);' '196: example_curvel | long double value = expl(-half); | long double value = expl(half);';
}

# Two of the three functions, without the third one.
case_a_function_that_misses_a_type() {
  local line='  return x + x;';
  printf '%s\n' 'double example_two(double x) {' "$line" '}' 'float example_twof(float x) {' "$line" '}' > include/three_types.h;
  expect_differences '1: example_twol | nothing | example_two() for long double';
  sed -i 's/example_twof(float/example_twol(long double/; s/^float/long double/' include/three_types.h;
  expect_differences '1: example_twof | nothing | example_two() for float';
  sed -i 's/example_two(double/example_twof(float/; s/^double/float/' include/three_types.h;
  expect_differences '1: example_two | nothing | example_twof() for double';
  mkdir -p .github;
  echo 'include/three_types.h | example_two | nothing | example_twof() for double | nobody needs it' > .github/types.txt;
  expect_no_report types.sh .github/types.txt include/three_types.h;

  # A function for long double alone is none of the three.
  printf '%s\n' 'long double example_three(long double x) {' "$line" '}' 'float example_threef(float x) {' "$line" '}' > include/one_type.h;
  expect_no_report types.sh .github/types.txt include/three_types.h include/one_type.h;

  # A third one with a wrong type is compared.
  printf '%s\n' 'double example_two(double x) {' "$line" '}' >> include/three_types.h;
  sed -i 's/^long double example_twol(long double/double example_twol(double/' include/three_types.h;
  rm .github/types.txt;
  expect_differences '4: example_twol | double example_twol(double x) { | long double example_twol(long double x) {';
}

# Function to add three headers, each with the functions for one type.
#
# Usage:
#   add_three_headers;
add_three_headers() {
  local data_path="$REPOSITORY_PATH/tests/data";
  cp "$data_path/three-types-bounds.h" include/bounds.h;
  cp "$data_path/three-headers.h" include/parts.h;
  cp "$data_path/three-headers-float.h" include/parts_float.h;
  cp "$data_path/three-headers-long-double.h" include/parts_long_double.h;
}

# Function to change one of the three headers, and to compare what types.sh reports.
#
# Arguments:
#   $1 - The header.
#   $2 - What it holds once.
#   $3 - What stands there instead.
#   $4... - The differences, each with its header and line.
#
# Usage:
#   expect_planted_in include/parts_float.h '0.25F * x' '0.5F * x' 'include/parts_float.h:25: example_quarterf | return 0.5F * x; | return 0.25F * x;';
expect_planted_in() {
  local header=$1;
  local old_text=$2;
  local new_text=$3;
  shift 3;
  add_three_headers;
  replace "$header" "$old_text" "$new_text";
  {
    echo "What differs from the function for double, and .github/types.txt doesn't name. Each line says what the function has, and what it should have:";
    printf '  %s\n' "$@";
  } > "$CASE_PATH/expected.txt";
  expect_report types.sh "$CASE_PATH/expected.txt" .github/types.txt include/*.h;
}

# The three functions in three headers. A mistake is named with its own header and line.
case_the_three_types_in_three_headers() {
  local double_header='include/parts.h';
  local float_header='include/parts_float.h';
  local long_header='include/parts_long_double.h';
  drop_license;
  add_three_headers;
  name_functions example_{eighth,is_near,quarter,tenth}{,f,l};
  expect_no_report types.sh .github/types.txt include/*.h;
  expect passes unit-tests;

  # The code and the comments.
  expect_planted_in "$float_header" 'return 0.25F * x;' 'return 0.5F * x;' "$float_header:25: example_quarterf | return 0.5F * x; | return 0.25F * x;";
  expect_planted_in "$long_header" 'A long double near 0 gives 0.' 'A long double near 0 stays.' "$long_header:12: example_quarterl | A long double near 0 stays. | A long double near 0 gives 0.";
  expect_planted_in "$float_header" 'A tenth of it.' 'A part of it.' "$float_header:47: example_tenthf | @return float A part of it. | @return float A tenth of it.";
  expect_planted_in "$long_header" 'return 0.5L * example_quarterl(x);' 'return 0.5L * example_quarter(x);' "$long_header:38: example_eighthl | return 0.5L * example_quarter(x); | return 0.5L * example_quarterl(x);";

  # A function of another header, for the wrong type.
  expect_planted_in "$float_header" 'example_is_nearf(x' 'example_is_near(x' "$float_header:22: example_quarterf | if (example_is_near(x, 1e-9F)) { | if (example_is_nearf(x, 1e-9F)) {";

  # A mistake in the one for double shows in both others, and one that is missing beside the first.
  expect_planted_in "$double_header" 'return 0.1 * x;' 'return 0.2 * x;' "$float_header:51: example_tenthf | return 0.1F * x; | return 0.2F * x;" "$long_header:51: example_tenthl | return 0.1L * x; | return 0.2L * x;";
  expect_planted_in "$long_header" 'example_tenthl(' 'example_part(' "$double_header:50: example_tenthl | nothing | example_tenth() for long double";

  # The list names the header of the function that differs.
  mkdir -p .github;
  echo "$double_header | example_tenthl | nothing | example_tenth() for long double | nobody needs it" > .github/types.txt;
  expect_no_report types.sh .github/types.txt include/*.h;
}

# A line of the list names one difference, both sides of it, and says why.
case_the_list_of_the_three_types() {
  local start='include/three_types.h | example_sumf | ';
  local wrong_line="no difference fits this line. Remove it, or write it as <file> | <function> | <what it has> | <what it should have> | <the reason>";
  add_three_types;

  # The function for double has changed, and the one for float hasn't.
  replace include/three_types.h $'    sum += values[i];\n  }\n  return sum;\n}\n\n/**\n * Add up some values.\n *\n * @param const float' $'    sum -= values[i];\n  }\n  return sum;\n}\n\n/**\n * Add up some values.\n *\n * @param const float';
  printf '%s\n' "What differs from the function for double, and .github/types.txt doesn't name. Each line says what the function has, and what it should have:" \
    '  include/three_types.h:238: example_sumf | sum += (double)values[i]; | sum -= values[i];' \
    '  include/three_types.h:257: example_suml | sum += values[i]; | sum -= values[i];' \
    ".github/types.txt:5: $wrong_line: ${start}sum += (double)values[i]; | sum += values[i]; | the sum is a double" > "$CASE_PATH/expected.txt";
  expect_report types.sh "$CASE_PATH/expected.txt" .github/types.txt include/three_types.h;

  # A line without a reason, one that is there twice, and one with too few parts.
  add_three_types;
  sed -i '6s/ | the sum is a double$/ |/' .github/types.txt;
  printf '%s\n' "${start}double sum = 0.0; | float sum = 0.0F; | the same line again" "${start}double sum" >> .github/types.txt;
  printf '%s\n' ".github/types.txt:6: write the reason at the end, after a |: ${start}return (float)sum; | return sum; |" \
    ".github/types.txt:7: $wrong_line: ${start}double sum = 0.0; | float sum = 0.0F; | the same line again" \
    ".github/types.txt:8: $wrong_line: ${start}double sum" > "$CASE_PATH/expected.txt";
  expect_report types.sh "$CASE_PATH/expected.txt" .github/types.txt include/three_types.h;

  # Two equal differences need two lines.
  add_three_types;
  replace include/three_types.h '  float floor = 0x1p-3F; // It is 0.125 here.' $'  value += 1.0F;\n  float floor = 0x1p-3F; // It is 0.125 here.\n  value += 1.0F;';
  echo 'include/three_types.h | example_curvef | value += 1.0F; | nothing | the first one' >> .github/types.txt;
  expect_differences '170: example_curvef | value += 1.0F; | nothing';
  echo 'include/three_types.h | example_curvef | value += 1.0F; | nothing | the second one' >> .github/types.txt;
  expect_no_report types.sh .github/types.txt include/three_types.h;
}

# Bold text and backquotes in a comment, and the stars that aren't bold text. A text and a character
# of the code may have both.
case_marks_in_a_comment() {
  cp "$REPOSITORY_PATH/tests/data/marks-in-a-comment.c" src/marks_in_a_comment.c;
  expect_report style.sh "$REPOSITORY_PATH/tests/data/marks-in-a-comment.txt" src/marks_in_a_comment.c;
}

# Conditions, answers, results that are dropped, and constants that were cut off.
case_plain_conditions() {
  cp "$REPOSITORY_PATH/tests/data/plain-conditions.c" src/plain_conditions.c;
  expect_report forms.sh "$REPOSITORY_PATH/tests/data/plain-conditions.txt" src/plain_conditions.c;
  # A test drops many results, and nobody asks there.
  cp src/plain_conditions.c tests/plain_conditions.c;
  grep -v 'nobody needs the result' "$REPOSITORY_PATH/tests/data/plain-conditions.txt" | sed 's/^src/tests/' > "$CASE_PATH/expected.txt";
  expect_report forms.sh "$CASE_PATH/expected.txt" tests/plain_conditions.c;
}

# A prototype that stands in the way of the order, and a question that could change
# something. A test may ask a question by a call that changes something.
case_the_order_of_the_functions() {
  cp "$REPOSITORY_PATH/tests/data/order-of-functions.c" src/order_of_functions.c;
  expect_report statements.sh "$REPOSITORY_PATH/tests/data/order-of-functions.txt" src/order_of_functions.c;
  cp src/order_of_functions.c tests/order_of_functions.c;
  grep -v 'changes nothing' "$REPOSITORY_PATH/tests/data/order-of-functions.txt" | sed 's/^src/tests/' > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" tests/order_of_functions.c;
}

# What the README says about the sources, its longest line, and about a contribution.
# The README of this repository follows its own rules.
case_the_readme_of_this_repository() {
  local script='';
  cp "$REPOSITORY_PATH/README.md" "$REPOSITORY_PATH/LICENSE" .;
  # Its steps download the headers of other libraries.
  LIBRARY_NAME=c-library-ci expect_no_report readme.sh README.md LICENSE;
  for script in style forms statements spelling; do
    expect_no_report "$script.sh" README.md;
  done;
}

case_a_readme_that_leaves_something_out() {
  local sentence='A library reads the file, and gives each line to the function that the program has chosen for the';
  expect passes unit-tests;
  echo 'You may do what you want.' > LICENSE;
  # A line of 100 characters, one of them with two bytes; one more; a table, a block of
  # code and a link that nobody can split. The second block names no language.
  printf '%s\n' "$sentence é." "$sentence size." "| $sentence size |" '```text' "$sentence size." '```' '  ```' '  7' '  ```' "- https://example.invalid/$(printf 'a%.0s' {1..100})" > README.md;
  printf '%s\n' 'README.md:2: split the line: it has 103 characters, and 100 are the limit.' \
    'README.md:7: name the language of this block behind the ```, such as c or bash; an output is text.' > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE;

  # Each source, and no other one. What another section says doesn't count.
  printf '%s\n' '# libexample' '- `writer.c` writes.' '## How it is built' '- `src/reader.c` reads.' '- `old.c` and `my_example.c` are gone.' '## Example' '`example.c`' > README.md;
  printf '%s\n' 'README.md: name src/example.c in the section "## How it is built", and say what it does.' \
    'README.md: name src/writer.c in the section "## How it is built", and say what it does.' \
    'README.md:5: leave my_example.c out: src/ has no such file.' 'README.md:5: leave old.c out: src/ has no such file.' > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE src/example.c src/reader.c src/writer.c;

  # The section itself, and the one that Apache-2.0 and the GPL need.
  printf '%s\n' '# libexample' > README.md;
  cp "$REPOSITORY_PATH/LICENSE" .;
  printf '%s\n' 'README.md: write the section "## Contributing": a contribution has to be under the license of the library too.' > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE;
  printf '%s\n' '                    GNU GENERAL PUBLIC LICENSE' > LICENSE;
  expect fails unit-tests 'write the section "## How it is built"';
  expect_lines unit-tests 'write the section "## Contributing"' 1;
  printf '%s\n' '## How it is built' '`example.c` has `example_repeat()` and `example_add()`.' '## Contributing' 'Everybody can.' >> README.md;
  expect passes unit-tests;
}

# A test that reads a file of the repository, and one whose file has the same name in
# each run: both pass alone. The job shows what a run that failed wrote to stderr too.
case_tests_that_need_their_folder() {
  local start='  int failures = test_example_repeat();';
  local message='failed when they ran twice at the same time in an empty folder.';
  replace tests/main.c "$start" "$start"$'\n  FILE *stream = fopen("README.md", "rb");\n  failures += check("the file is there", stream != NULL);\n  if (stream != NULL) {\n    fclose(stream);\n  } else {\n    fprintf(stderr, "stderr: nothing to read\\n");\n  }';
  expect fails unit-tests "$message";
  expect_lines unit-tests 'FAIL: the file is there' 2;
  expect_lines unit-tests 'stderr: nothing to read' 2;
  replace tests/main.c 'fopen("README.md", "rb")' 'fopen("build/count.txt", "wbx")';
  replace tests/main.c '    fclose(stream);' $'    thrd_sleep(&(struct timespec){.tv_sec = 2}, NULL);\n    fclose(stream);\n    remove("build/count.txt");';
  replace tests/main.c '#include <string.h>' $'#include <string.h>\n#include <threads.h>';
  echo 'THREADS="yes"' >> .github/library.conf;
  expect fails unit-tests "$message";
  expect_lines unit-tests 'FAIL: the file is there' 1;
  expect_lines unit-tests 'stderr: nothing to read' 1;
}

# Two checks that print the same line, and the number that only goes down.
case_a_line_that_two_checks_print() {
  replace tests/main.c '"%s: %s\n", is_right ? "PASS" : "FAIL", description' '"[%s] %s\n", is_right ? "Passed" : "Failed", description';
  expect passes unit-tests;
  replace tests/main.c '"a text is repeated"' '"no text gives NULL"';
  replace tests/main.c '"the largest sum fits"' '"the smallest sum fits"';
  expect fails unit-tests 'the tests print 2 lines more than once, and 0 are allowed.';
  expect_lines unit-tests '[Passed] no text gives NULL' 3;
  echo 'REPEATED_TEST_LINES="2"' >> .github/library.conf;
  expect passes unit-tests;
  sed -i 's/^REPEATED_TEST_LINES=.*/REPEATED_TEST_LINES="3"/' .github/library.conf;
  expect fails unit-tests 'set REPEATED_TEST_LINES="2" in library.conf';
  sed -i 's/^REPEATED_TEST_LINES=.*/REPEATED_TEST_LINES="many"/' .github/library.conf;
  expect fails unit-tests 'REPEATED_TEST_LINES must hold a number, such as 12.';
}

# The files say what each line shows: those that nothing needs, and those that only look so.
case_a_header_without_a_use() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local files=();
  cd "$data_path/includes" || return 1;
  files=(include/*.h src/*.c src/*.h tests/*.c);
  expect_report includes.sh "$data_path/includes.txt" "${files[@]}" -- -std=c11 -I"$PWD/include";
}

# The files say what each one shows. A header may stand in each branch of an #if.
case_a_header_that_a_file_includes_twice() {
  local data_path="$REPOSITORY_PATH/tests/data";
  cd "$data_path/includes-twice" || return 1;
  expect_report includes.sh "$data_path/includes-twice.txt" src/example.c src/passed_on.c src/right.c src/wrong.c src/wrong_branch.c src/wrong.h -- -std=c11;
}

# A function is public when a header declares it, and "shared" is only a part of such a name.
case_arguments_that_can_change_places() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local output_file="$CASE_PATH/arguments.txt";
  expect passes linters '==> arguments that can change places without a word of the compiler. This is a list, and no mistake:';
  expect passes linters 'src/example.c:';
  cd "$data_path/arguments" || return 1;
  "$REPOSITORY_PATH/scripts/arguments.sh" include/places.h src/places.c -- -std=c11 > "$output_file" 2>&1 || report 'arguments.sh fails with a list, and the list is no mistake.';
  if ! diff "$data_path/arguments.txt" "$output_file" > "$CASE_PATH/difference.txt"; then
    report "the list of arguments.sh is another one: $(cat "$CASE_PATH/difference.txt")";
  fi;

  # A file that clang-tidy can't read would leave the list short.
  cd "$CASE_PATH" || return 1;
  echo 'void broken(unknown_type first);' > broken.c;
  if "$REPOSITORY_PATH/scripts/arguments.sh" broken.c -- -std=c11 > "$output_file" 2>&1; then
    report "arguments.sh passes with a file that clang-tidy can't read.";
  fi;
}

# The two headers say what each name shows.
case_the_headers_of_two_versions() {
  local data_path="$REPOSITORY_PATH/tests/data/interface";
  local output_file="$CASE_PATH/interface.txt";
  "$REPOSITORY_PATH/scripts/interface.sh" "$data_path/old" "$data_path/new" > "$output_file" 2>&1 || report 'interface.sh fails with a list, and the list is no mistake.';
  if ! diff "$REPOSITORY_PATH/tests/data/interface.txt" "$output_file" > "$CASE_PATH/difference.txt"; then
    report "the list of interface.sh is another one: $(cat "$CASE_PATH/difference.txt")";
  fi;
  "$REPOSITORY_PATH/scripts/interface.sh" "$data_path/old" "$data_path/old" > "$output_file" 2>&1 || report 'interface.sh fails with the same headers.';
  if [ -s "$output_file" ]; then
    report "interface.sh finds a difference between a header and itself: $(cat "$output_file")";
  fi;
  mkdir broken;
  echo 'int word_count(int first;' > broken/word.h;
  if "$REPOSITORY_PATH/scripts/interface.sh" "$data_path/old" broken > "$output_file" 2>&1; then
    report "interface.sh passes with a header that it can't read.";
  fi;
}

# Function to make a repository of the example with a release, where the jobs look for it.
#
# Arguments:
#   $1    - The tag.
#   $2... - Further tags on the same files.
#
# Usage:
#   release_example v1.9.0;
release_example() {
  local release_path="$CASE_PATH/pins/libexample.git";
  local tag='';
  mkdir -p "$release_path";
  cp -R .github CITATION.cff LICENSE NOTICE README.md include src tests "$release_path/";
  git -C "$release_path" init --quiet;
  git -C "$release_path" add .;
  git -C "$release_path" -c user.name=test -c user.email=test@example.invalid commit --quiet --allow-empty -m "Release $1";
  for tag in "$@"; do
    git -C "$release_path" tag "$tag";
  done;
  export PINS_URL="file://$CASE_PATH/pins";
}

# The release before 2.0.0 is 1.10.0 and not 1.9.0, and 3.0.0 is a later one.
case_a_new_version_that_breaks_a_program() {
  set_version 2.0.0;
  release_example v1.9.0;
  echo 'size_t example_old(int number);' >> include/example.h;
  release_example v1.10.0 v3.0.0;
  replace include/example.h $'\n''size_t example_old(int number);' '';
  expect passes linters '==> what is different for a program since v1.10.0:';
  expect passes linters 'gone: example_old()';

  # The release is this version, so the work after it says nothing yet.
  echo 'size_t example_new(int number);' >> include/example.h;
  release_example v2.0.0;
  expect passes linters '==> the public headers promise the same as those of v2.0.0.';
  replace include/example.h 'example_new(int number)' 'example_new(long number)';
  expect passes linters 'changed: example_new(): it was "size_t (int)", and it is "size_t (long)"';
  replace CITATION.cff 'version: 2.0.0' 'version: 2.0.1';
  expect fails linters 'Error: 2.0.1 has the same main version as v2.0.0, so a program that was built with that one has to go on with it.';
  echo 'COMPATIBLE_CHANGES="example_new: a long takes each int, and nobody calls it"' >> .github/library.conf;
  expect passes linters 'changed: example_new(): it was "size_t (int)", and it is "size_t (long)"';
  replace include/example.h $'\n''size_t example_new(long number);' '';
  sed -i '/^COMPATIBLE_CHANGES=/d' .github/library.conf;
  expect fails linters 'gone: example_new()';
}

# Nobody has to have a release. A repository that nobody can read stops no job, but for the one
# that GitHub runs in this repository itself: there, a comparison that is left out is an error.
case_a_library_without_a_release() {
  local unread="Warning: the releases of libexample can't be read, so its headers are compared with none.";
  export PINS_URL="file://$CASE_PATH/pins";
  expect passes linters "$unread";
  write_down_pauses 'if [ "$1" -eq 60 ] && [ -d "$CASE_PATH/later" ]; then mv "$CASE_PATH/later" "$CASE_PATH/pins"; fi;';
  GITHUB_REPOSITORY=somebody/other expect passes linters "$unread";
  GITHUB_REPOSITORY=somebody/libexample expect fails linters 'cannot read the releases of libexample, to compare its headers with the last one: 4 tries in ';
  expect_pauses '5 20 60';
  release_example next;
  mv "$CASE_PATH/pins" "$CASE_PATH/later";
  GITHUB_REPOSITORY=somebody/libexample expect passes linters 'libexample: linters passed.';
  expect_pauses '5 20 60 5 20 60';
}

# Function to check which token git had when the linters asked for the releases.
#
# Arguments:
#   $1 - The token; "none" when git had to ask without one.
#
# Usage:
#   expect_token token-of-the-pins;
expect_token() {
  local expected=$1;
  local token='';
  expect passes linters '==> the public headers promise the same as those of v1.2.0.';
  token=$(< "$CASE_PATH/token.txt");
  if [ "$token" != "$expected" ]; then
    report "git asks for the releases with this token: $token; expected: $expected.";
  fi;
}

# The token of the pins is gone before the tests start, and the releases are read after them. The
# token of the library itself comes first, because the other one may read the pins only.
case_the_releases_of_a_private_library() {
  local git_program='';
  git_program=$(command -v git);
  release_example v1.2.0;
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'if [[ " $* " == *" ls-remote --tags "* ]]; then' '  token=none;' \
    '  if [[ "$*" == *x-access-token* ]]; then token=$GH_TOKEN; fi;' '  echo "$token" > "$CASE_PATH/token.txt";' 'fi;' "exec '$git_program' \"\$@\";" > "$CASE_PATH/programs/git";
  chmod +x "$CASE_PATH/programs/git";
  export PATH="$CASE_PATH/programs:$PATH";
  expect_token none;
  GH_TOKEN=token-of-the-pins expect_token token-of-the-pins;
  GH_TOKEN=token-of-the-pins OWN_TOKEN=token-of-the-library expect_token token-of-the-library;
}

# What the build makes has the main version of CITATION.cff in its name. The name without a number
# is the link for the build of a program, and another library has a number of its own.
case_a_readme_that_names_another_file() {
  local fence='```';
  local wrong='CITATION.cff has the main version 5, and the build makes this file.';
  local files=(libword.so.5 libword.a);
  printf '%s\n' '# libword' 'It needs libother.so.4, libwords.so.4 and otherlibword.so.4.' '## Installation' "${fence}bash" 'curl -o libword.so.5' 'ldconfig -p | grep libword.so' "$fence" 'Or link libword.a.' > README.md;
  expect_no_report release_files.sh libword 5 README.md UPGRADING.md "${files[@]}";
  printf '%s\n' '# libword' 'It makes libword.so.4, and libword_test.so.50 for the tests.' "${fence}bash" 'ln -sf libword.so.5.1.0 libword.so; rm libword.so.6' "$fence" > README.md;
  printf '%s\n' "README.md:2: write libword.so.5, and not libword.so.4: $wrong" "README.md:2: write libword_test.so.5, and not libword_test.so.50: $wrong" \
    "README.md:4: write libword.so.5, and not libword.so.5.1.0: $wrong" "README.md:4: write libword.so.5, and not libword.so.6: $wrong" > "$CASE_PATH/expected.txt";
  expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 README.md UPGRADING.md "${files[@]}";

  # The names have to stand where the installation is told, and for a release everywhere.
  printf 'README.md: name %s: a release gets this file, and without its name nobody installs it.\n' "${files[@]}" > "$CASE_PATH/expected.txt";
  printf '%s\n' '# libword' "${fence}text" '## Installation' "$fence" 'Link libword.so, otherlibword.a or libword.all.' > README.md;
  expect_no_report release_files.sh libword 5 README.md UPGRADING.md "${files[@]}";
  RELEASE_VERSION=5.0.0 expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 README.md UPGRADING.md "${files[@]}";
  echo '## Installation' >> README.md;
  expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 README.md UPGRADING.md "${files[@]}";
  rm README.md;
  expect_no_report release_files.sh libword 5 README.md UPGRADING.md "${files[@]}";
  RELEASE_VERSION=5.0.0 expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 README.md UPGRADING.md "${files[@]}";
}

# The first part is about the newest main version, and the others are about older ones.
case_an_upgrading_file_behind_the_version() {
  local fence='```';
  local wanted='begin with what the newest main version changes, under the heading "## From version 4 to version 5".';
  local newest='## From version 4 to version 5';
  printf '%s\n' '# Upgrading libword' "${fence}bash" '## A note' "$fence" "$newest" 'It asks for `libword.so.5`.' '## From version 3 to version 4' 'It asks for `libword.so.4`.' > UPGRADING.md;
  expect_no_report release_files.sh libword 5 no-readme.md UPGRADING.md;
  sed -i 's/libword.so.5/libword.so.4/' UPGRADING.md;
  echo 'UPGRADING.md:6: write libword.so.5, and not libword.so.4: CITATION.cff has the main version 5, and the build makes this file.' > "$CASE_PATH/expected.txt";
  expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 no-readme.md UPGRADING.md;
  sed -i "/^$newest\$/,+1d" UPGRADING.md;
  echo "UPGRADING.md:5: $wanted" > "$CASE_PATH/expected.txt";
  expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 no-readme.md UPGRADING.md;
  echo '# Upgrading libword' > UPGRADING.md;
  echo "UPGRADING.md: $wanted" > "$CASE_PATH/expected.txt";
  expect_report release_files.sh "$CASE_PATH/expected.txt" libword 5 no-readme.md UPGRADING.md;
}

# Function to make a library of family.sh, whose checks are one line of bash.
#
# Arguments:
#   $1    - The name.
#   $2    - The command that build.sh runs.
#   $3    - The lines of its deps.txt.
#   $4... - The tags.
#
# Usage:
#   release_family_library libthird 'true' 'libfirst v1.0.0 public' v1.0.0;
release_family_library() {
  local library=$1;
  local command=$2;
  local pins=$3;
  local library_path="$CASE_PATH/pins/$library.git";
  local tag='';
  shift 3;
  mkdir -p "$library_path/.github";
  printf '#!/bin/bash\n%s;\n' "$command" > "$library_path/.github/build.sh";
  chmod +x "$library_path/.github/build.sh";
  printf '# The pins.\n%s\n' "$pins" > "$library_path/.github/deps.txt";
  printf '%s\n' 'It needs libfirst 1.0.0 (v1.0.0), and not 110.0.' 'Another one needs 1.0.0.' > "$library_path/README.md";
  git -C "$library_path" init --quiet;
  git -C "$library_path" add .;
  git -C "$library_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add the library';
  for tag in "$@"; do
    git -C "$library_path" tag "$tag";
  done;
}

# The newest release is found by its numbers, each pin goes to the newest one of its main version,
# and the line of a failure names the pin that doesn't fit.
case_the_newest_releases_together() {
  local pins=$'libfirst v1.0.0 public\nlibsecond v1.0.0 public tests';
  export PINS_URL="file://$CASE_PATH/pins";
  release_family_library libfirst 'true' '' v1.0.0 v1.9.0 v1.10.0 v2.0.0;
  release_family_library libsecond 'true' '' v1.0.0 v1.2.0;
  release_family_library libthird '! grep -q "^libsecond v1.2.0 public tests$" .github/deps.txt' "$pins" v1.0.0;
  release_family_library libfourth 'grep -q "^libfirst v1.10.0 public$" .github/deps.txt && grep -qxF "It needs libfirst 1.10.0 (v1.10.0), and not 110.0." README.md && grep -qxF "Another one needs 1.0.0." README.md' "$pins" v1.0.0;
  release_family_library libfifth 'false' "$pins" v0.1.0;
  release_family_library libsixth 'true' "$pins" next;
  printf '%s\n' '# The libraries.' libfirst libsecond libthird libfourth libfifth libsixth > names.txt;
  GITHUB_STEP_SUMMARY="$CASE_PATH/summary.txt" "$REPOSITORY_PATH/scripts/family.sh" names.txt > "$CASE_PATH/family.txt" 2>&1 && report 'family.sh passes with two libraries that fail.';
  if ! diff "$REPOSITORY_PATH/tests/data/family.txt" "$CASE_PATH/summary.txt" > "$CASE_PATH/difference.txt"; then
    report "the lines of family.sh are others: $(cat "$CASE_PATH/difference.txt")";
  fi;
  if ! grep -qF 'Error: 2 of 6 libraries failed.' "$CASE_PATH/family.txt"; then
    report "family.sh doesn't count the failures: $(tail -n 3 "$CASE_PATH/family.txt")";
  fi;
  "$REPOSITORY_PATH/scripts/family.sh" names.txt libfirst libfourth > "$CASE_PATH/family.txt" 2>&1 || report "family.sh fails with two good libraries: $(tail -n 3 "$CASE_PATH/family.txt")";
  if grep -qF 'libsecond v1.2.0: passes' "$CASE_PATH/family.txt"; then
    report 'family.sh tests a library that nobody named.';
  fi;
  CLONE_PAUSES='' "$REPOSITORY_PATH/scripts/family.sh" missing.txt > "$CASE_PATH/family.txt" 2>&1 && report 'family.sh passes without a list.';
}

# The first header of another library stands before one of the system, and after the own one
# stand one of each kind. The lines of the other file are in their order.
case_headers_out_of_their_order() {
  local right_lines=('#include <float.h>' '#include <limits.h>' '#include <third.h>' '#include "own.h"');
  local use='int planted_count(void) { return DBL_DIG + CHAR_BIT + third_count() + own_count(); }';
  local reason='move this line up: the headers of the system come first, then those of other libraries, then the ones of this library';
  mkdir other;
  printf '%s\n' 'int third_count(void);' > other/third.h;
  printf '%s\n' 'int fourth_count(void);' > other/fourth.h;
  printf '%s\n' 'int own_count(void);' > src/own.h;
  printf '%s\n' "${right_lines[@]}" 'int planted_count(void);' "$use" > src/right_order.c;
  printf '%s\n' '#include <third.h>' '#include <float.h>' '#include "own.h"' '#include <limits.h>' '#include <fourth.h>' \
    'int planted_count(void);' "${use/third_count()/third_count() + fourth_count()}" > src/wrong_order.c;
  printf "src/wrong_order.c:%s: $reason\n" 2 4 5 > "$CASE_PATH/expected.txt";
  expect_report includes.sh "$CASE_PATH/expected.txt" src/right_order.c src/wrong_order.c -- -std=c11 -I"$PWD/other";
}

# A header brings others along, but a file names those of the names that it uses itself.
case_a_standard_name_without_its_header() {
  cp "$REPOSITORY_PATH/tests/data/standard-names.c" src/standard_names.c;
  cp "$REPOSITORY_PATH/tests/data/standard-names.h" src/standard_names.h;
  expect_report includes.sh "$REPOSITORY_PATH/tests/data/standard-names.txt" src/standard_names.c src/standard_names.h -- -std=c11;
}

# The list of the files behind this header is longer than a pipe can hold. A tool that stops
# reading early breaks the pipe then. GitHub's machine ignores the signal for it, as this case
# does, and the one that writes would say so in the report.
case_a_header_made_of_many_files() {
  {
    printf '%s\n' '#ifndef MANY_FILES_H' '#define MANY_FILES_H';
    seq --format='#line 1 "part_%.0f.h"' 40000;
    printf '%s\n' 'extern int part_count;' '#endif';
  } > src/many_files.h;
  printf '%s\n' '#include <float.h>' '#include "many_files.h"' 'int part_count = 40000;' > src/planted.c;
  echo 'src/planted.c:1: remove this line: the file uses no name of <float.h>, and compiles without it' > "$CASE_PATH/expected.txt";
  (
    trap '' PIPE;
    expect_report includes.sh "$CASE_PATH/expected.txt" src/planted.c -- -std=c11 -I"$PWD/include";
  );
}

# The linters' job looks for them in the library and in its tests.
case_the_job_that_looks_for_headers() {
  expect passes linters;
  sed -i '0,/^#include/s//#include <float.h>\n#include/' src/example.c;
  sed -i '0,/^#include/s//#include <locale.h>\n#include/' tests/main.c;
  expect fails linters "a line #include has no use, stands too far down, or can't be read";
  expect_lines linters 'the file uses no name of <float.h>' 1;
  expect_lines linters 'the file uses no name of <locale.h>' 1;
}

# When nobody can know which headers a file needs, the check says why, and doesn't pass. The
# reason is what the compiler says about the header, and not the macros that it prints before.
case_a_file_whose_headers_nobody_can_judge() {
  local flags=(-std=c11 -I"$PWD/include");
  local line_count=0;
  mkdir programs;
  start_file src/planted.c;
  printf '%s\n' '#include "nowhere.h"' >> src/planted.c;
  expect_reason 'nowhere.h: No such file' includes.sh src/planted.c -- "${flags[@]}";
  start_file src/planted.c;
  printf '%s\n' '#ifdef NO_MACHINE_SETS_THIS' '#include "nowhere.h"' '#endif' 'extern int planted;' >> src/planted.c;
  expect_reason 'the compiler can'"'"'t read "nowhere.h"' includes.sh src/planted.c -- "${flags[@]}";
  expect_reason 'nowhere.h: No such file' includes.sh src/planted.c -- "${flags[@]}";
  line_count=$(wc -l < "$CASE_PATH/report.log");
  if [ "$line_count" -gt 5 ]; then
    report "includes.sh prints $line_count lines about a header that isn't there; expected: 5 at most.";
  fi;
  start_file src/planted.c;
  printf '%s\n' 'int planted = missing_name;' >> src/planted.c;
  expect_reason "src/planted.c doesn't compile" includes.sh src/planted.c -- "${flags[@]}";
  start_file src/planted.c;
  printf '%s\n' '#include <float.h>' 'extern int planted;' >> src/planted.c;
  # This one has the right version, and can't read a file.
  printf '%s\n' '#!/bin/bash' '[ "$1" = --version ] && echo "LLVM version 21.1.0" && exit 0;' 'exit 1;' > programs/clang-tidy-21;
  chmod +x programs/clang-tidy-21;
  PATH="$PWD/programs:$PATH" expect_reason "so nobody knows whether it needs <float.h>" includes.sh src/planted.c -- "${flags[@]}";
}

# A pointer whose target is only read is const, a parameter as well as a variable.
case_a_pointer_that_is_only_read() {
  add_file only-read.c src/only_read.c;
  expect passes linters;
  sed -i 's/(const int \*numbers, size_t count)/(int *numbers, size_t count)/; s/  const int \*first = /  int *first = /' src/only_read.c;
  expect fails linters '[constParameterPointer]';
  expect_lines linters '[constVariablePointer]' 1;
}

# Six parameters pass, and seven don't.
case_a_function_with_seven_parameters() {
  start_file src/planted.c;
  printf '%s\n' 'int example_six(int a, int b, int c, int d, int e, int f);' 'int example_six(int a, int b, int c, int d, int e, int f) {' '  return a + b + c + d + e + f;' '}' >> src/planted.c;
  expect passes linters;
  sed -i 's/int f)/int f, int g)/; s/ + f;/ + f + g;/' src/planted.c;
  expect fails linters '[readability-function-size]';
}

# Each way to write a source, in the code and in the README, and what looks like one.
# The report is the same for lines that end with CR LF, and when the last one has no end.
case_the_sources_of_a_file() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local content='';
  cp "$data_path/sources.c" src/sources.c;
  cp "$data_path/sources.md" README.md;
  expect_report sources.sh "$data_path/sources.txt" README.md src/sources.c;
  sed 's/$/\r/' "$data_path/sources.c" > src/sources.c;
  sed 's/$/\r/' "$data_path/sources.md" > README.md;
  expect_report sources.sh "$data_path/sources.txt" README.md src/sources.c;
  content=$(cat "$data_path/sources.md");
  printf '%s' "$content" > README.md;
  expect_report sources.sh "$data_path/sources.txt" README.md src/sources.c;
}

# A standard in a header, first without the section, then without its name, without
# its link, and right. A test may name one, and nobody asks for it.
case_a_standard_that_the_readme_leaves_out() {
  local place='';
  replace tests/main.c " * Print one check's result." " * Print one check's result, as RFC 5424 says.";
  expect passes unit-tests;
  replace include/example.h ' * Repeat a text.' ' * Repeat a text for each level of RFC 5424.';
  place=$(grep -n 'RFC 5424' include/example.h);
  place="include/example.h:${place%%:*}: RFC 5424";
  expect fails unit-tests "$place stands here, and README.md has no section";
  replace README.md '## Example' '## Standards and papers'$'\n\n''The levels.'$'\n\n''## Example';
  expect fails unit-tests "$place stands here, and not in the section";
  replace README.md 'The levels.' 'The levels of RFC 5424.';
  expect fails unit-tests "$place has no link in the section";
  replace README.md 'RFC 5424.' '[RFC 5424](https://www.rfc-editor.org/rfc/rfc5424).';
  expect passes unit-tests;
  rm README.md;
  expect fails unit-tests "$place stands here, and README.md has no section";
}

# A file that can't be read isn't one without a source.
case_a_file_that_the_sources_cannot_be_read_from() {
  if "$REPOSITORY_PATH/scripts/sources.sh" README.md src/example.c src/missing.c > "$CASE_PATH/report.log" 2>&1; then
    report "sources.sh passes without one of its files.";
  fi;
  if ! grep -qF 'Error: cannot read src/missing.c.' "$CASE_PATH/report.log"; then
    report "sources.sh doesn't say which file it can't read.";
  fi;
}

# The forms that gcc refuses by itself, so forms.sh has no rule for them. Each line
# holds a part of gcc's message and the statement, which starts a function here.
case_forms_that_gcc_refuses() {
  local line='';
  local content='';
  local start='int example_add(int first, int second, int *sum) {';
  content=$(cat src/example.c);
  while IFS= read -r line; do
    printf '%s\n' "${content/"$start"/"$start"$'\n'"  ${line#* | }"}" > src/example.c;
    expect fails sanitizers "${line%% | *}";
  done < "$REPOSITORY_PATH/tests/data/forms-that-gcc-refuses.txt";
}

# Each check of linters.txt and of queries.txt finds at least one planted mistake (see
# case_the_planted_mistakes), and has its place in the README.
case_the_checks_of_the_linters() {
  local line='';
  local check='';
  while IFS= read -r check; do
    if ! grep -qF -- "| queries.sh | [$check]" "$REPOSITORY_PATH/tests/data/mistakes/mistakes.txt"; then
      report "no planted mistake is for $check.";
    fi;
    if ! grep -qF -- "| \`$check\` |" "$REPOSITORY_PATH/README.md"; then
      report "README.md doesn't explain $check.";
    fi;
  done < <(sed -nE 's/^#: ([a-z-]+) \|.*/\1/p' "$REPOSITORY_PATH/scripts/queries.txt");
  while IFS= read -r line; do
    if [[ -z "$line" || "$line" == '#'* ]]; then
      continue;
    fi;
    check=${line#* | };
    check=${check%% | *};
    if ! grep -qF -- "| linters.sh | [$check]" "$REPOSITORY_PATH/tests/data/mistakes/mistakes.txt"; then
      report "no planted mistake is for $check.";
    fi;
    if ! grep -qF -- "| \`$check\` |" "$REPOSITORY_PATH/README.md"; then
      report "README.md doesn't explain $check.";
    fi;
  done < "$REPOSITORY_PATH/scripts/linters.txt";
}

# What clang-query says about right and wrong lines, each finding with its name. An exception that
# nothing needs is a finding, and so is a file that clang can't read.
case_what_clang_query_finds() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local files=(include/questions.h src/questions.c);
  cp "$data_path/questions.h" include/questions.h;
  cp "$data_path/questions.c" src/questions.c;
  expect_report queries.sh "$data_path/questions.txt" '' $'public-int question_run\ncount-int question_run.length\npublic-int question_compare_function' "${files[@]}" -- -std=c11;
  # A check that is off has no exceptions, and the others stay.
  grep -v -e '\[public-int\]' -e '\[number-alone\]' "$data_path/questions.txt" > "$CASE_PATH/expected.txt";
  expect_report queries.sh "$CASE_PATH/expected.txt" 'public-int misc-no-recursion number-alone' $'public-int question_gone\ncount-int question_run.length' "${files[@]}" -- -std=c11;
  # A test asks for the header too, and its own lines are the ones that count.
  mkdir -p tests/more;
  printf '%s\n' '#include "../../include/questions.h"' 'int get_length(int length) {' '  return length ? 1 : 0;' '}' > tests/more/questions.c;
  echo 'tests/more/questions.c:3: length is a number, and only a bool stands alone: compare it with 0, or make it a bool when it says yes or no. [number-alone]' > "$CASE_PATH/expected.txt";
  expect_report queries.sh "$CASE_PATH/expected.txt" '' '' tests/more/questions.c -- -std=c11;
  replace tests/more/questions.c 'length ?' '(length > 0) ?';
  expect_no_report queries.sh '' '' tests/more/questions.c -- -std=c11;
  echo 'library.conf: the check public-int finds no question_gone to let through. Take it out.' > "$CASE_PATH/expected.txt";
  expect_report queries.sh "$CASE_PATH/expected.txt" '' 'public-int question_gone' tests/more/questions.c -- -std=c11;
}

# An answer with a (void) in front of it is a mistake when the library can change the function. In a test, that holds for
# the functions of the tests. A true is a number in C11 and a bool in C23, and both become a value of an enum.
case_an_answer_that_the_library_throws_away() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local standard='';
  cp "$data_path/own-answers.h" include/own_answers.h;
  cp "$data_path/own-answers.c" src/own_answers.c;
  mkdir -p other tests/more;
  printf '%s\n' 'int other_save(const char *text);' 'int __real_own_save(const char *text);' > other/other.h;
  for standard in c11 c23; do
    expect_report queries.sh "$data_path/own-answers.txt" public-int '' include/own_answers.h src/own_answers.c -- -std="$standard" -Iother;
  done;
  echo 'int save_all(void);' > tests/more/save_all.h;
  printf '%s\n' '#include "../../include/own_answers.h"' '#include "save_all.h"' 'void check_all(void) {' '  (void)own_open("a");' '  (void)save_all();' '}' > tests/more/check_all.c;
  echo 'tests/more/check_all.c:5: the answer of save_all() is thrown away, and the function belongs to this library: look at the answer, or let the function give none. [own-answer]' > "$CASE_PATH/expected.txt";
  expect_report queries.sh "$CASE_PATH/expected.txt" '' '' tests/more/check_all.c -- -std=c11;
}

# The dependencies can lie outside of the library's folder, as with DEV_PREFIX. What clang-query finds
# in their headers is left out without a word, and a mistake in the library's own file is told.
case_a_header_outside_of_the_library() {
  mkdir "$CASE_PATH/outside";
  printf '%s\n' 'int word_save(const char *text, int length);' > "$CASE_PATH/outside/word.h";
  printf '%s\n' '#include <word.h>' '' 'int save(const char *text);' '' 'int save(const char *text) {' '  return word_save(text, 1) == 0 ? 1 : 0;' '}' > src/save.c;
  expect_no_report queries.sh '' '' src/save.c -- -std=c11 -I"$CASE_PATH/outside";
  replace src/save.c 'word_save(text, 1) == 0 ?' 'word_save(text, 1) ?';
  echo 'src/save.c:6: word_save() is a number, and only a bool stands alone: compare it with 0, or make it a bool when it says yes or no. [number-alone]' > "$CASE_PATH/expected.txt";
  expect_report queries.sh "$CASE_PATH/expected.txt" '' '' src/save.c -- -std=c11 -I"$CASE_PATH/outside";
}

# A sizeof with a type is a mistake where the result goes into a variable.
case_a_size_that_names_a_type() {
  cp "$REPOSITORY_PATH/tests/data/sizes.c" src/sizes.c;
  mkdir -p other;
  printf '%s\n' '#include <stddef.h>' 'void* allocator_allocate(size_t count, size_t size);' 'void* allocator_allocate_zeroed(size_t count, size_t size);' 'void* allocator_resize(void *block, size_t count, size_t size);' 'void keep(double *first, char *text, size_t size);' > other/allocator.h;
  expect_report queries.sh "$REPOSITORY_PATH/tests/data/sizes.txt" '' '' src/sizes.c -- -std=c11 -Iother;
}

# The block that a call makes larger is lost when its result goes where the block was.
case_a_block_that_a_failed_call_loses() {
  local name='';
  for name in realloc reallocarray allocator_resize allocator_make_room; do
    printf '%s\n' '/** Make a text longer. */' 'char* make_longer(const char *word, size_t length) {' '  char *text = copy_word(word);' "  text = $name(text, length, 1);" '  return text;' '}' > src/longer.c;
    echo "src/longer.c:4: keep the old pointer until $name() has worked: give the result another name." > "$CASE_PATH/expected.txt";
    expect_report statements.sh "$CASE_PATH/expected.txt" src/longer.c;
    replace src/longer.c "  text = $name" "  char *longer_text = $name";
    replace src/longer.c '  return text;' '  return longer_text;';
    expect_no_report statements.sh src/longer.c;
  done;
}

# clang-query ends well when a file has a mistake, or when it doesn't know a flag.
case_a_file_that_clang_query_cannot_read() {
  local line='';
  mkdir -p src/broken;
  while IFS= read -r line; do
    printf '%s\n' '/** Get a number. */' "${line#* | }" > src/broken/file.c;
    echo "src/broken/file.c:2: ${line%% | *} [clang-query can't read this]" > "$CASE_PATH/expected.txt";
    expect_report queries.sh "$CASE_PATH/expected.txt" '' '' src/broken/file.c -- -std=c11;
  done <<'END'
'missing.h' file not found | #include <missing.h>
expected expression | int get(int number) { return number +; }
use of undeclared identifier 'other' | int get(void) { return other; }
END
  echo 'int get(int number);' > src/broken/file.c;
  expect_no_report queries.sh '' '' src/broken/file.c -- -std=c11;
  expect_reason "unknown argument: '-fno-such'" queries.sh '' '' src/broken/file.c -- -std=c11 -fno-such;
  expect_reason 'no such file or directory' queries.sh '' '' src/broken/none.c -- -std=c11;
  expect_reason 'file(s) could not be checked' queries.sh '' '' src/broken/none.c src/broken/file.c -- -std=c11;
  # Of a file outside of the three folders, no finding would be shown.
  echo "int number;" > example.c;
  expect_reason 'looks at the files of include/, src/ and tests/, and not at "example.c"' queries.sh '' '' example.c -- -std=c11;
}

# clang-query leaves out a question that it can't read, and nobody would miss the answers. The same
# goes for a question that belongs to no check, and for a check without a question.
case_a_question_that_nobody_can_ask() {
  local queries="$CASE_PATH/scripts/queries.txt";
  local line='';
  local message='';
  cp -r "$REPOSITORY_PATH/scripts" "$CASE_PATH/scripts";
  ask() {
    "$CASE_PATH/scripts/queries.sh" '' 'public-int example_add' include/example.h -- -std=c11 2>&1;
  }
  if ! ask > "$CASE_PATH/ask.log"; then
    report "the questions find something in the example: $(cat "$CASE_PATH/ask.log")";
  fi;
  while IFS='|' read -r line message; do
    { cat "$REPOSITORY_PATH/scripts/queries.txt"; echo "${line//@/|}"; } > "$queries";
    if ask > "$CASE_PATH/ask.log" || ! grep -qF -- "$message" "$CASE_PATH/ask.log"; then
      report "queries.sh doesn't say \"$message\" about the line $line, but: $(cat "$CASE_PATH/ask.log")";
    fi;
  done <<'END'
match functionDecl(isNoMatcher()).bind("public-int")|Matcher not found: isNoMatcher
match functionDecl().bind("other")|queries.txt binds the name other, and no line
#: other @ all @ {name} is wrong.|queries.txt names the check other, and no question of it binds this name.
END
}

# The settings for a function that returns an int, and for one that counts in an int.
case_an_int_with_a_reason() {
  local setting='INT_RESULTS="example_add: says 0 for a sum that fits"';
  sed -i '/^INT_RESULTS=/d' .github/library.conf;
  expect fails linters 'include/example.h:56: example_add() returns an int';
  expect_lines linters '[public-int]' 1;
  echo "$setting" >> .github/library.conf;
  expect passes linters;
  sed -i 's/^INT_RESULTS=.*/INT_RESULTS="example_add: says 0 for a sum that fits; example_gone: nobody calls it"/' .github/library.conf;
  expect fails linters 'library.conf: the check public-int finds no example_gone to let through. Take it out.';
  sed -i 's/^INT_RESULTS=.*/INT_RESULTS="example_add: yes"/' .github/library.conf;
  expect fails linters 'library.conf: INT_RESULTS must hold the reason why example_add is an int.';
  sed -i 's/^INT_RESULTS=.*/INT_RESULTS="example_add"/' .github/library.conf;
  expect fails linters "library.conf: INT_RESULTS can't have the entry \"example_add\".";
  sed -i "s/^INT_RESULTS=.*/$setting/" .github/library.conf;
  replace include/example.h 'int example_add(int first, int second, int *sum);' $'int example_add(int first, int second, int *sum);\n\n/** Print. */\nvoid example_print(int length);';
  expect fails linters 'example_print.length counts, so make it a size_t';
  echo 'INT_COUNTS="example_print.length: is what printf() takes"' >> .github/library.conf;
  expect passes linters;
}

# One mistake for each tool, in the source and in a test, and a library that turns
# the checks off.
case_what_the_linters_find() {
  add_code src/example.c recursion.c;
  replace tests/main.c 'int main(void) {' "$(cat "$REPOSITORY_PATH/tests/data/bit-and.c" "$REPOSITORY_PATH/tests/data/recursion.c")"$'\n\nint main(void) {';
  expect fails linters 'example_factorial';
  expect_lines linters 'src/example.c:' 1;
  expect_lines linters 'tests/main.c:' 2;
  expect_lines linters '[misc-no-recursion]' 2;
  expect_lines linters '[bitwiseOnBoolean]' 1;

  # Each of the two places is a failure alone.
  echo 'CHECKS_OFF="misc-no-recursion"' >> .github/library.conf;
  expect fails linters '[bitwiseOnBoolean]';
  expect_lines linters '[misc-no-recursion]' 0;
  echo 'CHECKS_OFF="misc-no-recursion bitwiseOnBoolean"' >> .github/library.conf;
  expect passes linters '==> misc-no-recursion is off: library.conf names it in CHECKS_OFF.';
  echo 'CHECKS_OFF="no-recursion"' >> .github/library.conf;
  expect fails linters 'there is no check with the name no-recursion.';
}

# A result that nobody looks at is a mistake, also in a test. There, the functions of
# C are left out: a test closes many files that it only reads.
case_a_result_that_nobody_looks_at() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  int sum = 0;\n  (void)example_add(1, 2, &sum);\n  fclose(stdin);';
  expect passes linters;
  replace tests/main.c '(void)example_add' 'example_add';
  expect fails linters '[bugprone-unused-return-value]';
  expect_lines linters 'tests/main.c:' 1;
  replace tests/main.c '  example_add' '  (void)example_add';
  add_code src/example.c unused-result.c;
  expect fails linters '[bugprone-unused-return-value]';
  expect_lines linters 'src/example.c:' 1;
  # One name turns off both places.
  echo 'CHECKS_OFF="bugprone-unused-return-value"' >> .github/library.conf;
  expect passes linters '==> bugprone-unused-return-value is off: library.conf names it in CHECKS_OFF.';
}

# Both tools need the headers of the pins, those that only the tests have, and the
# macros of the tests. Without them they can't read these functions.
case_what_the_linters_need_to_read_a_file() {
  add_pin public;
  replace tests/greeting_main.c '  free(word);' $'  printf("%" WORD_FORMAT "\\n", word);\n  free(word);';
  expect passes linters;
  replace .github/library.conf 'LINK="-lword"' 'TEST_LINK="-lword"';
  sed -i 's/^libword v1.0.0 public$/& tests/' .github/deps.txt;
  echo 'TEST_DEFINES="EXAMPLE_TEST_FUNCTION=static"' >> .github/library.conf;
  echo 'C_STANDARD="gnu17"' >> .github/library.conf;
  replace tests/main.c 'int main(void) {' $'/**\n * Get a number.\n *\n * @return int\n *   Always 1.\n */\nEXAMPLE_TEST_FUNCTION int get_one(void) {\n  return 1;\n}\n\nint main(void) {\n  if (get_one() != 1) {\n    return EXIT_FAILURE;\n  }';
  expect passes linters;
}

# A tool of another version, or none, must not pass for a library without a mistake.
case_a_tool_of_another_version() {
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'echo "Cppcheck 1.0";' > "$CASE_PATH/programs/cppcheck";
  chmod +x "$CASE_PATH/programs/cppcheck";
  PATH="$CASE_PATH/programs:$PATH" expect fails linters 'cppcheck 2.19 is not installed.';
  rm "$CASE_PATH/programs/cppcheck";
  # A machine can have it under both names.
  printf '%s\n' '#!/bin/bash' 'echo "LLVM version 9.0.1";' > "$CASE_PATH/programs/clang-tidy";
  chmod +x "$CASE_PATH/programs/clang-tidy";
  cp "$CASE_PATH/programs/clang-tidy" "$CASE_PATH/programs/clang-tidy-21";
  PATH="$CASE_PATH/programs:$PATH" expect fails linters 'clang-tidy 21.1 is not installed.';
  rm "$CASE_PATH/programs/clang-tidy" "$CASE_PATH/programs/clang-tidy-21";
  printf '%s\n' '#!/bin/bash' 'echo "LLVM version 9.0.1";' > "$CASE_PATH/programs/clang-query";
  chmod +x "$CASE_PATH/programs/clang-query";
  cp "$CASE_PATH/programs/clang-query" "$CASE_PATH/programs/clang-query-21";
  PATH="$CASE_PATH/programs:$PATH" expect fails linters 'clang-query 21.1 is not installed.';
}

# The machine has every other program.
case_a_machine_without_clang() {
  mkdir "$CASE_PATH/programs";
  ln -s /usr/bin/* "$CASE_PATH/programs/";
  rm -f "$CASE_PATH/programs/clang";
  PATH="$CASE_PATH/programs" expect fails sanitizers 'clang is not installed.';
}

# A file that a tool can't read could hide a mistake.
case_a_file_that_the_linters_cannot_read() {
  echo 'int example_broken(' >> src/example.c;
  expect fails linters '[syntaxError: ';
}

# clang alone looks for the declaration of a function. C11 has no strdup(), and gnu17
# has it.
case_a_function_without_a_declaration() {
  replace src/example.c 'char *result = malloc(text_length * count + 1);' 'char *result = (count == 1) ? strdup(text) : malloc(text_length * count + 1);';
  expect fails linters '[clang-diagnostic-implicit-function-declaration: ';
  echo 'C_STANDARD="gnu17"' >> .github/library.conf;
  expect passes linters;
}

# A mistake in a header is printed once, and not for each file that includes it.
case_a_header_with_a_mistake() {
  replace include/example.h 'int example_add(int first, int second, int *sum);' "$(cat "$REPOSITORY_PATH/tests/data/unused-result.c" "$REPOSITORY_PATH/tests/data/recursion.c")"$'\n\nint example_add(int first, int second, int *sum);';
  expect fails linters '[bugprone-unused-return-value]';
  expect_lines linters '[bugprone-unused-return-value]' 1;
  expect_lines linters '[misc-no-recursion]' 1;
  expect_lines linters '/../' 0;
  # A test two folders down names the header in another way, and it is the same place.
  mkdir -p tests/more;
  printf '%s\n' '#include "../../include/example.h"' '/** Ask for a number. */' 'int more_get(void);' '/** {@inheritdoc} */' 'int more_get(void) {' '  return 1;' '}' > tests/more/more.c;
  expect fails linters '[misc-no-recursion]';
  expect_lines linters '[misc-no-recursion]' 1;
  expect_lines linters 'tests/more/include' 0;
}

# What the checks say about each planted mistake, and the number in the README.
case_the_planted_mistakes() {
  local result='';
  mkdir "$CASE_PATH/temporary";
  if ! TMPDIR="$CASE_PATH/temporary" "$REPOSITORY_PATH/tests/mistakes.sh" > "$CASE_PATH/mistakes.log" 2>&1; then
    report "mistakes.sh finds a difference: $(cat "$CASE_PATH/mistakes.log")";
  fi;
  if [ -n "$(ls -A "$CASE_PATH/temporary")" ]; then
    report "mistakes.sh leaves its folder behind.";
  fi;
  result=$(tail -n 1 "$CASE_PATH/mistakes.log");
  if [ -z "$result" ] || ! grep -qF -- "$result" "$REPOSITORY_PATH/README.md"; then
    report "README.md doesn't say this: $result";
  fi;
}

# One planted mistake has a name that is the end of another's. When its message is gone, the message of
# the other one doesn't count for it.
case_a_mistake_whose_name_ends_another() {
  (
    PROJECT_PATH=$CASE_PATH;
    FILES=(as_int.c status_as_int.c);
    JOBS=(queries.sh queries.sh);
    TEXTS=('[int-from-enum]' '[int-from-enum]');
    declare -A FOUND_FILES=([as_int.c]=1 [status_as_int.c]=1);
    OTHER_MESSAGE_PATTERN='^other';
    source <(sed -n '/^compare_messages() {$/,/^}$/p' "$REPOSITORY_PATH/tests/mistakes.sh");
    mkdir "$PROJECT_PATH/src" && touch "$PROJECT_PATH/src/as_int.c" "$PROJECT_PATH/src/status_as_int.c";
    echo 'status_as_int.c | queries.sh | src/status_as_int.c:1: [int-from-enum]' > "$PROJECT_PATH/messages.txt";
    compare_messages > "$CASE_PATH/one.log" && echo 'passes' >> "$CASE_PATH/one.log";
    echo 'as_int.c | queries.sh | src/as_int.c:1: [int-from-enum]' >> "$PROJECT_PATH/messages.txt";
    compare_messages > "$CASE_PATH/both.log" && echo 'passes' >> "$CASE_PATH/both.log";
  );
  printf '%s\n' 'as_int.c: queries.sh no longer says: [int-from-enum]' 'The checks find 2 of 2 planted mistakes.' > "$CASE_PATH/one.txt";
  printf '%s\n' 'The checks find 2 of 2 planted mistakes.' 'passes' > "$CASE_PATH/both.txt";
  if ! cmp -s "$CASE_PATH/one.txt" "$CASE_PATH/one.log" || ! cmp -s "$CASE_PATH/both.txt" "$CASE_PATH/both.log"; then
    report "compare_messages() takes one name for another: $(cat "$CASE_PATH/one.log" "$CASE_PATH/both.log")";
  fi;
}

# Files that end their lines with CR LF or a CR alone, that never end a comment or
# a text, and that hold nothing. The report has the order of the files.
case_the_lines_of_odd_files() {
  printf 'int first;\rint second; int third;\r\nint fourth; int fifth;\r\n' > src/returns.c;
  printf 'int first;\n/* never ends;\nint second; int third;' > src/open_comment.c;
  printf 'char *first = "never ends;\nint second; int third;\n' > src/open_text.c;
  printf '' > src/empty.c;
  printf 'int first(void) {\n  if (second) {\n' > src/open_brackets.c;
  printf '%s\n' 'src/returns.c:2: write one statement on each line.' 'src/returns.c:3: write one statement on each line.' \
    'src/open_text.c:2: write one statement on each line.' 'src/open_comment.c:3: write one statement on each line.' \
    'src/open_brackets.c:1: a bracket has no partner; each branch of an #if must have both.' > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" src/returns.c src/open_text.c src/empty.c src/open_comment.c src/open_brackets.c;
}

# Every kind of token, each with its line, as the rules get them.
case_the_tokens_of_a_file() {
  local index=0;
  local differences='';
  (
    export LC_ALL=C;
    source "$REPOSITORY_PATH/scripts/tokens.sh";
    read_tokens "$REPOSITORY_PATH/tests/data/tokens.c";
    for index in "${!TOKEN_KINDS[@]}"; do
      echo "${TOKEN_LINES[index]} ${TOKEN_KINDS[index]} ${TOKEN_TEXTS[index]}";
    done;
  ) > "$CASE_PATH/tokens.log" 2>&1;
  differences=$(diff "$REPOSITORY_PATH/tests/data/tokens.txt" "$CASE_PATH/tokens.log");
  if [ -n "$differences" ]; then
    report "tokens.sh splits tokens.c another way: $differences";
  fi;
}

# On one core and on all: the missing file is noticed while others wait, or at the
# end.
case_a_file_that_cannot_be_read() {
  local script='';
  local options=();
  local expected='';
  for script in names.sh style.sh statements.sh forms.sh signatures.sh; do
    options=();
    if [ "$script" = 'names.sh' ]; then
      options=('' '');
    fi;
    if OMP_NUM_THREADS=1 "$REPOSITORY_PATH/scripts/$script" "${options[@]}" src/missing.c src/example.c > "$CASE_PATH/one-core.log" 2>&1; then
      report "$script passes on one core without one of its files.";
    fi;
    if "$REPOSITORY_PATH/scripts/$script" "${options[@]}" src/example.c src/missing.c > "$CASE_PATH/all-cores.log" 2>&1; then
      report "$script passes without one of its files.";
    fi;
    for expected in 'Error: cannot read src/missing.c.' 'Error: 1 file(s) could not be checked.'; do
      if ! grep -qF "$expected" "$CASE_PATH/one-core.log" || ! grep -qF "$expected" "$CASE_PATH/all-cores.log"; then
        report "$script doesn't say \"$expected\"";
      fi;
    done;
  done;
}

# A check keeps its results in a folder of its own. It ends when it cannot make
# one, and leaves nothing behind.
case_the_folder_of_the_results() {
  if TMPDIR="$CASE_PATH/missing" "$REPOSITORY_PATH/scripts/style.sh" src/example.c > "$CASE_PATH/report.log" 2>&1; then
    report "style.sh passes without a folder for its results.";
  fi;
  if ! grep -qF 'Error: cannot create a folder for the results.' "$CASE_PATH/report.log"; then
    report "style.sh doesn't say that it has no folder for its results.";
  fi;
  mkdir "$CASE_PATH/results";
  if ! TMPDIR="$CASE_PATH/results" "$REPOSITORY_PATH/scripts/style.sh" src/example.c > "$CASE_PATH/report.log" 2>&1; then
    report "style.sh fails on a file without a mistake.";
  fi;
  if [ -n "$(ls "$CASE_PATH/results")" ]; then
    report "style.sh leaves its results behind.";
  fi;
}

# Each branch of the #if starts a block, and one } ends both.
case_a_bracket_without_its_partner() {
  replace src/example.c '  if (sum == NULL) {' $'#ifdef EXAMPLE_NEVER_SET\n  if (first == 0) {\n#else\n  if (sum == NULL) {\n#endif';
  expect_failures 'unit-tests' 'a bracket has no partner; each branch of an #if must have both.';
}

# The header is the last file the check reads.
case_a_header_with_two_guards() {
  expect_failures '';
  add_file wrong-guard.h tests/wrong_guard.h;
  expect fails unit-tests 'tests/wrong_guard.h:12: put the include guard above all the code.';
  expect fails unit-tests 'tests/wrong_guard.h:14: one header has one include guard.';
  expect fails unit-tests 'tests/wrong_guard.h: end the header with #endif // WRONG_GUARD_H.';
  expect_lines unit-tests 'wrong_guard' 3;
}

case_a_name_that_starts_with_an_underscore() {
  expect_failures '';
  replace src/example.c '/** {@inheritdoc} */
int example_add(' '/**
 * Give one.
 *
 * @return int
 *   One.
 */
static int _example_one(void) {
  return 1;
}

/** {@inheritdoc} */
int example_add(';
  expect fails unit-tests '_example_one starts with an underscore, which C keeps for itself';
}

case_another_librarys_header_in_quotes() {
  add_pin public;
  replace src/example.c '#include "../include/example.h"' $'#include "../include/example.h"\n#include "word.h"';
  replace src/example.c 'size_t text_length = strlen(text);' 'size_t text_length = strlen(text) + sizeof(WORD_FORMAT) - sizeof("s");';
  expect_failures 'unit-tests' "src/example.c:27: write #include <word.h>: quotes are for the library's own headers.";
}

# In a comment, a text or the README's own words, a name is only a word.
case_words_that_are_not_names() {
  add_code src/example.c other-words.c;
  sed -i '0,/^#include/s//#include <inttypes.h>\n#include/' src/example.c;
  expect passes 'coverage write';
  printf '%s\n' 'The word camelCase, and `anotherOne`.' '```bash' 'export someValue=1;' '```' >> README.md;
  # What a build leaves behind isn't the library's code.
  mkdir -p build/old;
  echo 'int oldValue;' > build/old/more.c;
  # Only the check after the names refuses the code: it has a macro with parameters.
  expect fails unit-tests 'write a static function, not a macro with parameters.';
  expect_lines unit-tests 'write it in' 0;
  printf '%s\n' '```c' 'int readmeValue = 1;' '```' >> README.md;
  expect_failures 'unit-tests' 'readmeValue has capitals and small letters';
}

case_a_file_with_a_capital() {
  printf '%s\n' 'extern const int example_number;' > src/moreText.c;
  expect_failures 'unit-tests' 'src/moreText.c:1: moreText.c is a file: write its name in snake_case.';

  # Another folder is right, and an empty file has no code.
  mkdir src/more;
  echo 'int first;' | tee src/more/plain.c > src/more/plain.c.h;
  printf '' > src/emptyFile.c;
  echo 'src/more/plain.c.h:1: plain.c.h is a file: write its name in snake_case.' > "$CASE_PATH/expected.txt";
  expect_report names.sh "$CASE_PATH/expected.txt" '' '' src/more/plain.c src/more/plain.c.h src/emptyFile.c;
}

case_a_name_that_must_be_different() {
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n\n/**\n * Names from before the rule.\n */\n#define old_size 8\nextern int exampleOld;';
  expect fails unit-tests ': exampleOld has capitals and small letters';
  echo 'ALLOWED_NAMES="exampleOld old_size"' >> .github/library.conf;
  expect passes unit-tests;
  replace .github/library.conf 'exampleOld' 'exampleGone exampleOld';
  expect fails unit-tests 'ALLOWED_NAMES holds exampleGone, which is not in the code.';
}

# The macros, the member and the parameter are not public functions.
case_a_function_without_the_prefix() {
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n#include <stdlib.h>';
  add_code include/example.h one-public-function.h;
  allow_ints example_add example_apply run;
  expect passes 'coverage write';
  # Without the setting, the prefix is the name of the library.
  expect fails unit-tests 'twice is a public function: start it with a prefix of the library, example.';
  expect_lines unit-tests 'REPEAT is a public macro: start it with a prefix of the library, EXAMPLE.' 1;
  expect_lines unit-tests 'start it with' 2;
  echo 'FUNCTION_PREFIXES="other example"' >> .github/library.conf;
  expect_failures 'unit-tests' 'twice is a public function: start it with a prefix of the library, other example.';
  expect_lines unit-tests 'start it with' 2;
  # A prefix is a whole word.
  replace .github/library.conf 'other example' 'example twic';
  expect fails unit-tests 'twice is a public function';
  sed -i -e 's/ twice(/ example_twice(/' -e 's/define REPEAT(/define EXAMPLE_REPEAT(/' include/example.h;
  expect fails unit-tests 'write a static function, not a macro with parameters.';
  expect_lines unit-tests 'start it with' 0;
  replace .github/library.conf 'example twic' 'Example';
  expect_failures "$CHECKS" 'FUNCTION_PREFIXES must hold words in snake_case';
}

# A program that includes a header gets each name in it. What a header only uses can belong to
# another library, and what stands in a function belongs to the function.
case_a_public_name_without_the_prefix() {
  local data_path="$REPOSITORY_PATH/tests/data";
  cp "$data_path/public-names.h" include/public_names.h;
  expect_report names.sh "$data_path/public-names.txt" '' 'page word' include/public_names.h;
  cp "$data_path/public-names.h" src/public_names.h;
  expect_report names.sh "$data_path/public-names-of-src.txt" '' 'page word' src/public_names.h;
  # The macro for the analyzer has the name of its header.
  printf '%s\n' '#ifndef READER_ANALYZER_H' '#define READER_ANALYZER_H' '#define READER_FOR_ANALYZER' '#include "reader.h"' '#endif // READER_ANALYZER_H' > include/reader_analyzer.h;
  expect_no_report names.sh '' 'word' include/reader_analyzer.h;
  mv include/reader_analyzer.h include/writer_analyzer.h;
  echo 'include/writer_analyzer.h:3: READER_FOR_ANALYZER is a public macro: start it with a prefix of the library, WORD.' > "$CASE_PATH/expected.txt";
  expect_report names.sh "$CASE_PATH/expected.txt" '' 'word' include/writer_analyzer.h;
}

# A type of a function is no function. Its name stands in "(*name)" or before the
# parenthesis, and the declaration can go on over several lines.
case_the_types_of_functions() {
  cp "$REPOSITORY_PATH/tests/data/function-types.h" include/function_types.h;
  expect_report names.sh "$REPOSITORY_PATH/tests/data/function-types.txt" '' 'more' include/function_types.h;
  grep 'end its name with _function' "$REPOSITORY_PATH/tests/data/function-types.txt" > "$CASE_PATH/expected.txt";
  echo 'include/function_types.h:28: split_call is the type of a function: end its name with _function.' >> "$CASE_PATH/expected.txt";
  # Without a prefix of the library, nobody asks for one.
  expect_report names.sh "$CASE_PATH/expected.txt" '' '' include/function_types.h;
}

# Function to name every job in the library's settings.
#
# Usage:
#   name_every_job;
name_every_job() {
  local job='';
  sed -i '/_CALLS=/d' .github/library.conf;
  for job in $EVERY_JOB; do
    echo "$job=\"The self-test asks for it.\"" >> .github/library.conf;
  done;
}

# Each function of the list: in a library without a job, in one with all of them,
# in one with each job alone, and in a test.
case_the_risky_functions() {
  local job='';
  cp "$REPOSITORY_PATH/tests/data/risky-calls.c" src/risky_calls.c;
  cp "$REPOSITORY_PATH/tests/data/risky-calls.c" tests/risky_calls.c;
  expect_report calls.sh "$REPOSITORY_PATH/tests/data/risky-calls.txt" source '' src/risky_calls.c;
  expect_report calls.sh "$REPOSITORY_PATH/tests/data/risky-calls-with-jobs.txt" source "$EVERY_JOB" src/risky_calls.c;
  expect_report calls.sh "$REPOSITORY_PATH/tests/data/risky-calls-in-a-test.txt" source '' tests/risky_calls.c;
  for job in $EVERY_JOB; do
    grep -v "into $job," "$REPOSITORY_PATH/tests/data/risky-calls.txt" > "$CASE_PATH/expected.txt";
    expect_report calls.sh "$CASE_PATH/expected.txt" source "$job" src/risky_calls.c;
  done;
  # The same for those that C11 does not have, and for those of a thread.
  cp "$REPOSITORY_PATH/tests/data/system-calls.c" src/system_calls.c;
  cp "$REPOSITORY_PATH/tests/data/system-calls.c" tests/system_calls.c;
  expect_report calls.sh "$REPOSITORY_PATH/tests/data/system-calls.txt" source '' src/system_calls.c;
  expect_no_report calls.sh source "$EVERY_JOB" src/system_calls.c;
  expect_no_report calls.sh source '' tests/system_calls.c;
  for job in $EVERY_JOB; do
    grep -v "into $job," "$REPOSITORY_PATH/tests/data/system-calls.txt" > "$CASE_PATH/expected.txt";
    expect_report calls.sh "$CASE_PATH/expected.txt" source "$job" src/system_calls.c;
  done;
}

# Function to compare the calls that the unit tests job finds in the compiled
# files with the ones it should find.
#
# Arguments:
#   $1 - The file with those, in tests/data/.
#
# Usage:
#   expect_hidden_calls hidden-calls.txt;
expect_hidden_calls() {
  local expected_file="$REPOSITORY_PATH/tests/data/$1";
  local differences='';
  expect fails unit-tests 'the source hides them behind a macro or a pointer';
  differences=$(grep '^[^ ]*planted' "$CASE_PATH/unit-tests.log" | diff "$expected_file" -);
  if [ -n "$differences" ]; then
    report "the job finds other calls: $differences";
  fi;
}

# For each job, one function behind a macro and one behind a pointer.
case_the_calls_that_the_source_hides() {
  sed -i '/_CALLS=/d' .github/library.conf;
  echo 'FUNCTION_PREFIXES="example planted give"' >> .github/library.conf;
  replace src/example.c 'char *result = malloc(text_length * count + 1);' 'char *result = NULL;';
  add_file hidden-calls.h include/planted.h;
  name_functions give_back;
  add_file hidden-calls.c src/planted.c;
  expect_hidden_calls hidden-calls.txt;
  name_every_job;
  expect_hidden_calls hidden-calls-with-jobs.txt;
}

# A source and a test can have the same name.
case_a_hidden_call_in_a_file_with_the_name_of_a_test() {
  add_file hidden-copy.c src/greeting_main.c;
  expect fails unit-tests 'src/greeting_main.c:26: leave strcpy() out: it writes past the end of its block.';
}

# The compiled files have no trace of it.
case_a_risky_call_behind_an_if() {
  sed -i '/_CALLS=/d' .github/library.conf;
  add_file a-call-behind-an-if.c src/planted.c;
  expect fails unit-tests 'src/planted.c:18: free() has one place: take liballocator.';
}

# gcc would write this message with fwrite(), which belongs to another job.
case_a_message_without_a_number() {
  drop_license;
  echo 'MESSAGE_CALLS="The self-test asks for it."' >> .github/library.conf;
  add_file a-text-without-a-number.c src/planted.c;
  expect passes unit-tests;
}

case_a_job_without_a_reason() {
  expect passes unit-tests;
  replace .github/library.conf 'MEMORY_CALLS="The example works without another library."' 'MEMORY_CALLS="yes"';
  expect_failures "$CHECKS" 'MEMORY_CALLS must hold the reason';
  sed -i '/MEMORY_CALLS/d' .github/library.conf;
  expect_failures 'unit-tests' 'src/example.c:41: malloc() has one place: take liballocator.';
}

# One spelling for each word: in code and comments, in any case, and inside of a longer name.
# Words that only look like one of the others pass, and so do the plurals of analysis. The
# byte at the end of a text has one name too.
case_a_word_with_two_spellings() {
  printf '%s\n' '/** Colour of the NEIGHBOUR, cancelled and labelling. */' 'int initialise_color(int is_neighbour);' '// The optimiser normalises; an organisation analyses, and it was analysed.' \
    '// We analyse the grey artefact in its centre: a licence.' '// Behind its NUL byte, annul returns NULL.' '// A null character, and a null pointer.' > src/words.c;
  printf '%s\n' '# libexample' 'Your four hours: emphasis, optimism, realism, controlled and propelled, two analyses, a surprise.' 'Its behaviour is standardised.' > README.md;
  printf '%s\n' 'src/words.c:1: write color, not colour.' 'src/words.c:1: write neighbor, not neighbour.' 'src/words.c:1: write canceled, not cancelled.' 'src/words.c:1: write labeling, not labelling.' \
    'src/words.c:2: write initialize, not initialise.' 'src/words.c:2: write neighbor, not neighbour.' \
    'src/words.c:3: write optimizer, not optimiser.' 'src/words.c:3: write normalizes, not normalises.' 'src/words.c:3: write organization, not organisation.' 'src/words.c:3: write analyzed, not analysed.' \
    'src/words.c:4: write analyze, not analyse.' 'src/words.c:4: write gray, not grey.' 'src/words.c:4: write artifact, not artefact.' 'src/words.c:4: write center, not centre.' 'src/words.c:4: write license, not licence.' 'src/words.c:5: write zero byte, not nul.' 'src/words.c:6: write zero byte, not null character.' \
    'README.md:3: write behavior, not behaviour.' 'README.md:3: write standardized, not standardised.' > "$CASE_PATH/expected.txt";
  expect_report spelling.sh "$CASE_PATH/expected.txt" src/words.c README.md;
  rm src/words.c;
  expect fails unit-tests 'write behavior, not behaviour';
}

# An example that ends with a failure says why. The examples of both files have each form once.
case_an_example_that_gives_no_reason() {
  local data_path="$REPOSITORY_PATH/tests/data";
  local header='/** Give a status its text. */ const char* word_status_text(enum word_status status);';
  cp "$data_path/reasons-said.md" README.md;
  expect_no_report reasons.sh README.md;
  cp "$data_path/reasons.md" README.md;
  expect_report reasons.sh "$data_path/reasons.txt" README.md;

  # A header of the library has the function that gives a status its text, and the message names it.
  echo "$header" > include/word.h;
  sed 's/$/ word_status_text() gives a status its text./' "$data_path/reasons.txt" > "$CASE_PATH/expected.txt";
  expect_report reasons.sh "$CASE_PATH/expected.txt" README.md include/example.h include/word.h;
  rm include/word.h;
  expect_reason 'missing.md' reasons.sh missing.md;
}

# The job says it too, and goes on to the other rules.
case_an_example_of_the_library_that_gives_no_reason() {
  expect passes unit-tests;
  sed -i '0,/^  return \(0\|EXIT_SUCCESS\);$/s//  if (argument_count > 9) {\n    return 1;\n  }\n&/; s/^int main(void) {$/int main(int argument_count, char **arguments) {\n  (void)arguments;/' README.md;
  expect fails unit-tests 'print the reason before "return 1;"';
  expect_lines unit-tests 'the examples above can end with a failure and say nothing' 1;
}

# The way to install a library from its clone: both steps in the one sentence of all libraries,
# with any line breaks, or both in blocks of code of one section. A README without the way
# passes too.
case_a_readme_with_the_way_to_build() {
  local fence='```';
  drop_license;
  printf '%s\n' '# libexample' '## Requirements' '`.github/build.sh` fetches the header.' > README.md;
  expect_no_report readme.sh README.md LICENSE;
  printf '%s\n' '# libexample' '## Installation' 'It is small. To build the library yourself, clone the repository, run' '`.github/build.sh`, and then `sudo' \
    '.github/build.sh install`, which writes to `/usr/local`, or to the folder in `PREFIX`. It is fast.' > README.md;
  expect_no_report readme.sh README.md LICENSE;
  printf '%s\n' '# libexample' '## Installation' "${fence}bash" '.github/build.sh   # and its tests' "$fence" 'Then:' "${fence}bash" 'sudo .github/build.sh install' "$fence" > README.md;
  expect_no_report readme.sh README.md LICENSE;
}

# Function to write a README whose steps have some lines of code. The first one is line 4.
#
# Arguments:
#   $1... - The lines.
#
# Usage:
#   write_steps 'sudo ldconfig';
write_steps() {
  local fence='```';
  printf '%s\n' '# libexample' '## Installation' "${fence}bash" "$@" "$fence" > README.md;
}

# The steps that download every header: each address written out, or a loop with the names, also
# over two lines. What a text links to is no download, and an address of another library says
# nothing about this one.
case_a_readme_that_downloads_every_header() {
  local address='https://raw.githubusercontent.com/somebody/libexample/$VERSION/include';
  local other='https://raw.githubusercontent.com/somebody/libother/$VERSION/include';
  local target='/usr/local/include';
  local headers=(include/word.h include/word_copy.h include/word_status_codes.h);
  drop_license;
  write_steps "sudo curl -fL $address/word.h -o $target/word.h";
  expect_no_report readme.sh README.md LICENSE include/word.h;
  write_steps "sudo curl -fL $address/word.h -o $target/word.h" "sudo curl -fL \"$address/word_copy.h\" --output \"$target/word_copy.h\"" \
    'sudo curl -fL \' "  $address/word_status_codes.h \\" "  -o $target/word_status_codes.h";
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";
  write_steps "curl -fLO $address/word.h -LO $address/word_copy.h -L $address/word_status_codes.h -o $target/word_status_codes.h";
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";
  write_steps 'for header in word word_copy word_status_codes; do' "  sudo curl -fL $address/\$header.h -o $target/\$header.h" 'done';
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";
  write_steps 'for name in word \' '    word_copy word_status_codes; do' "  sudo curl -fL \"$address/\${name}.h\" -o \"$target/\${name}.h\"" 'done';
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";
  write_steps 'VERSION=v1.0.0; for file in word.h word_copy.h word_status_codes.h' 'do' "  sudo curl -fL $address/\$file -o $target/\$file" 'done';
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";

  # No download at all, a link in the text, and the header of another library.
  write_steps 'sudo ldconfig';
  printf '%s\n' 'Here is an older one:' "$address/old.h" >> README.md;
  expect_no_report readme.sh README.md LICENSE "${headers[@]}";
  write_steps "sudo curl -fL $other/other.h -o $target/other.h";
  LIBRARY_NAME=libexample expect_no_report readme.sh README.md LICENSE "${headers[@]}";
}

# The steps of two libraries whose new headers nobody added; a name without a file, in an address
# and in a loop over two lines; and a header that gets the name of another one.
case_a_readme_that_leaves_a_header_out() {
  local address='https://raw.githubusercontent.com/somebody/libexample/$VERSION/include';
  local target='/usr/local/include';
  local why='without it, no program compiles that includes it, also through another header.';
  local gone='out of these steps: include/ has no such file, and the download ends with an error.';
  local headers=(include/word.h include/word_copy.h include/word_status_codes.h);
  drop_license;
  write_steps 'VERSION=v5.8.0' 'sudo curl -fL https://example.invalid/libexample.so -o /usr/local/lib/libexample.so' "sudo curl -fL $address/word.h -o $target/word.h";
  printf 'README.md:6: download %s in these steps too: %s\n' include/word_copy.h "$why" include/word_status_codes.h "$why" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE "${headers[@]}";
  write_steps "sudo curl -fL $address/word.h -o $target/word.h" "sudo curl -fL \\" "  $address/word_old.h \\" "  -o $target/word_old.h" "sudo curl -fL $address/word_copy.h -o $target/word_copy.h";
  printf '%s\n' "README.md:4: download include/word_status_codes.h in these steps too: $why" "README.md:5: leave word_old.h $gone" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE "${headers[@]}";
  write_steps 'for header in word word_old word_gone \' '    word_copy; do' "  sudo curl -fL $address/\$header.h -o $target/\$header.h" 'done';
  printf '%s\n' "README.md:6: download include/word_status_codes.h in these steps too: $why" "README.md:6: leave word_gone.h $gone" "README.md:6: leave word_old.h $gone" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE "${headers[@]}";
  write_steps "sudo curl -fL \"$address/word.h\" --output \"$target/word_copy.h\"" "sudo curl -fL $address/word_copy.h -o $target/word.h";
  printf '%s\n' 'README.md:4: save word.h under its own name, and not as word_copy.h.' 'README.md:5: save word_copy.h under its own name, and not as word.h.' > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE include/word.h include/word_copy.h;

  # A library that has no source, and the job itself, where the steps also download a header of
  # another library.
  write_steps "sudo curl -fL $address/word.h -o $target/word.h" "sudo curl -fL ${address/libexample/libother}/other.h -o $target/other.h";
  printf '%s\n' "README.md:4: download include/word_copy.h in these steps too: $why" > "$CASE_PATH/expected.txt";
  LIBRARY_NAME=libexample expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE include/word.h include/word_copy.h;
  printf '%s\n' '## How it is built' '`example.c` has `example_repeat()` and `example_add()`.' >> README.md;
  sed -i 's|/word\.h|/example.h|g' README.md;
  expect passes unit-tests;
  sed -i 's|/example\.h|/examples.h|g' README.md;
  expect fails unit-tests "README.md:4: download include/example.h in these steps too: $why";
  expect_lines unit-tests "README.md:4: leave examples.h $gone" 1;
}

# The install step alone; both steps in other words; and in blocks of code the build behind the
# install step, in another section, or with a job that builds no library.
case_a_readme_that_installs_what_nobody_built() {
  local fence='```';
  local problem='tell both steps in these words: "To build the library yourself, clone the repository, run `.github/build.sh`, and then `sudo .github/build.sh install`, which writes to `/usr/local`, or to the folder in `PREFIX`." In a fresh clone nothing is built, so the second step alone ends with an error.';
  drop_license;
  printf '%s\n' '# libexample' '## Installation' 'Clone the repository and run `.github/build.sh install`.' > README.md;
  printf '%s\n' "README.md:3: $problem" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE;
  printf '%s\n' '# libexample' '## Installation' 'To build both yourself, run `.github/build.sh`, and then `sudo .github/build.sh' 'install`.' > README.md;
  printf '%s\n' "README.md:4: $problem" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE;
  printf '%s\n' '# libexample' '## Tests' "${fence}bash" '.github/build.sh' '.github/build.sh linters' "$fence" '## Installation' "${fence}bash" '.github/build.sh linters' 'sudo .github/build.sh install' '.github/build.sh' "$fence" > README.md;
  printf '%s\n' "README.md:10: $problem" > "$CASE_PATH/expected.txt";
  expect_report readme.sh "$CASE_PATH/expected.txt" README.md LICENSE;
}

case_a_readme_without_code() {
  drop_license;
  printf '%s\n' '# libexample' '' '## How it is built' '' '`example.c` has `example_repeat()` and `example_add()`.' > README.md;
  expect passes unit-tests 'README.md: there is no example that can run, because no C block has an int main(). 0 fragment(s) left out.';
  rm README.md;
  expect passes unit-tests;
}

# The compiler writes down which CPU each job builds for. The linters build nothing.
case_the_cpu_of_each_job() {
  local check='';
  local expected='';
  local built_for='';
  unset MARCH;
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'printf "%s\n" "$@" | grep -e -march >> "$CASE_PATH/cpus.txt";' 'exec gcc "$@"' > "$CASE_PATH/programs/compiler";
  chmod +x "$CASE_PATH/programs/compiler";
  export CC="$CASE_PATH/programs/compiler";
  echo 'THREADS="yes"' >> .github/library.conf;
  for check in ${CHECKS/ linters/}; do
    rm -f "$CASE_PATH/cpus.txt";
    expect passes "$check";
    built_for=$(sort -u "$CASE_PATH/cpus.txt");
    expected='-march=x86-64-v2';
    if [ "$check" = 'unit-tests' ]; then
      expected='-march=native';
    fi;
    if [ "$built_for" != "$expected" ]; then
      report "$check builds with $built_for; expected: $expected.";
    fi;
  done;
  export MARCH=x86-64-v3;
  rm "$CASE_PATH/cpus.txt";
  expect passes unit-tests;
  built_for=$(sort -u "$CASE_PATH/cpus.txt");
  if [ "$built_for" != '-march=x86-64-v3' ]; then
    report "MARCH does not count: $built_for.";
  fi;
}

case_a_header_only_library() {
  rm -r src tests .github/library.conf;
  remove_readme_code;
  mkdir tests;
  echo 'NAME="libexample"' > .github/library.conf;
  allow_ints example_double;
  name_functions example_double;
  start_file include/example.h;
  sed -i 's/^ \* @brief .*/&\n *\n * Several threads can use it at the same time./' include/example.h;
  printf '%s\n' '#ifndef EXAMPLE_H' '#define EXAMPLE_H' '/**' ' * Double a number.' ' *' ' * @param int number' ' *   The number.' ' *' ' * @return int' ' *   Twice the number.' ' */' 'static inline int example_double(int number) {' '  return 2 * number;' '}' '#endif // EXAMPLE_H' >> include/example.h;
  start_file tests/main.c;
  printf '%s\n' '#include "../include/example.h"' '/**' ' * Check the double.' ' *' ' * @return int' ' *   0 when it is right, otherwise 1.' ' */' 'int main(void) {' '  return (example_double(2) == 4) ? 0 : 1;' '}' >> tests/main.c;
  add_box include/example.h tests/main.c;
  expect_failures '';
  expect_file present bin/libexample.app;
  expect_file absent bin/libexample.so;
  prepare_release;
  expect_attached 'v1.2.3 include/example.h LICENSE NOTICE';

  # It has no shared file, so it needs no version. The log says what is left out without one.
  rm CITATION.cff;
  expect passes linters 'Warning: CITATION.cff has no version of libexample, so its headers are compared with no release.';
}

# The question of the README is answered with no under Valgrind, and with yes everywhere else.
case_the_digits_of_a_long_double() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  long double one = strtold("1", NULL);\n  bool has_all_digits = (one + LDBL_EPSILON > one);\n  failures += check("the digits of a long double", has_all_digits);';
  sed -i '0,/^#include </s//#include <float.h>\n&/' tests/main.c;
  expect_failures 'valgrind' 'FAIL: the digits of a long double';
}

# A block that is only asked for counts, but gcc's sanitizers count what is used. The second part
# of their job, with clang's check, counts as the other jobs do.
case_the_memory_limit() {
  # The compiler would remove a block that nothing uses, so print where it is.
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  char *block = malloc(2000000000);\n  printf("%p\\n", (void *)block);\n  failures += check("2 GB of memory", block != NULL);\n  free(block);';
  expect_failures '';

  export MEMORY_LIMIT=1;
  expect_failures 'unit-tests sanitizers valgrind coverage' 'It had at most 1 GB of memory.';
  expect_lines sanitizers 'PASS: 2 GB of memory' 1;
  # Once among the failed checks, and once among the last lines of the tests.
  expect_lines sanitizers 'FAIL: 2 GB of memory' 2;
  export MEMORY_LIMIT=1.5;
  expect_failures "$CHECKS" 'MEMORY_LIMIT must be';
}

# A test that never stops asking for memory, first in the program of the tests, then
# in one whose output is compared.
case_a_test_that_takes_all_the_memory() {
  local file='';
  local job='';
  export MEMORY_LIMIT=1;
  echo 'THREADS="yes"' >> .github/library.conf;
  for file in tests/main.c tests/greeting_main.c; do
    cp "$file" "$CASE_PATH/right.c";
    replace "$file" 'int main(void) {' $'int main(void) {\n  for (unsigned i = 0; i < 1000; i++) {\n    char *block = malloc(50000000);\n    memset(block, 1, 50000000);\n    printf("%d\\n", block[i]);\n  }';
    replace "$file" '#include <stdio.h>' $'#include <stdio.h>\n#include <stdlib.h>\n#include <string.h>';
    for job in unit-tests sanitizers thread-sanitizer valgrind coverage; do
      expect fails "$job" 'It had at most 1 GB of memory. If it ran out of it, set MEMORY_LIMIT to more.';
      expect_lines "$job" 'MEMORY_LIMIT' 1;
    done;
    expect fails sanitizers 'hard rss limit exhausted (1024Mb';
    expect fails thread-sanitizer 'hard rss limit exhausted (1024Mb';
    cp "$CASE_PATH/right.c" "$file";
  done;
}

# A test that waits for a letter that never comes. The last job looks at two threads.
case_a_test_that_never_ends() {
  local job='';
  export TEST_SECONDS=5;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  while (getchar() != 0) {\n  }';
  for job in unit-tests sanitizers valgrind coverage thread-sanitizer; do
    expect fails "$job" 'Error: libexample.app still ran after 5 seconds, and was stopped. If it only needs longer, set TEST_SECONDS to more. The last line that it printed: PASS: no memory gives NULL';
    expect_lines "$job" 'MEMORY_LIMIT' 0;
  done;
}

case_a_test_that_never_ends_with_clang() {
  export TEST_SECONDS=5;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n#ifdef __clang__\n  while (getchar() != 0) {\n  }\n#endif';
  expect fails sanitizers 'libexample.app still ran after 5 seconds, and was stopped.';
  expect_lines sanitizers "the tests pass with gcc's sanitizers" 0;
}

# A program that waits for a file which only the library's folder has.
case_two_runs_that_never_end() {
  export TEST_SECONDS=5;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  FILE *file = fopen("tests/main.c", "r");\n  while (file == NULL && getchar() != 0) {\n  }\n  fclose(file);';
  expect fails unit-tests 'libexample.app, which ran twice at the same time in an empty folder, still ran after 5 seconds, and was stopped.';
  expect_lines unit-tests 'the tests passed on their own' 0;
}

case_an_output_test_that_never_ends() {
  export TEST_SECONDS=5;
  replace tests/greeting_main.c 'int main(void) {' $'int main(void) {\n  while (getchar() != 0) {\n  }';
  expect fails unit-tests 'libexample.greeting.app still ran after 5 seconds, and was stopped. If it only needs longer, set TEST_SECONDS to more. It printed nothing.';
}

# In the job unit-tests, signal() is refused before the tests run.
case_a_test_that_goes_on_after_the_signal() {
  export TEST_SECONDS=2;
  replace tests/main.c '#include <limits.h>' $'#include <limits.h>\n#include <signal.h>';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  signal(SIGTERM, SIG_IGN);\n  while (getchar() != 0) {\n  }';
  expect fails coverage 'libexample.app still ran after 2 seconds, and was stopped.';
}

# The system does this to a program when the memory of the machine runs out.
case_a_test_that_the_system_kills() {
  replace tests/main.c '#include <limits.h>' $'#include <limits.h>\n#include <signal.h>';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  raise(SIGKILL);';
  expect fails coverage 'Error: the tests failed.';
  expect_lines coverage 'It had at most 12 GB of memory.' 1;
}

# A signal to the job, such as Ctrl-C, stops its tests too. setsid gives the job a group of
# its own, as a terminal does.
case_a_job_that_is_stopped() {
  local program="$CASE_PATH/library/build/coverage/libexample.app";
  local job_id='';
  local try=0;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  while (getchar() != 0) {\n  }';
  setsid .github/build.sh coverage > "$CASE_PATH/coverage.log" 2>&1 &
  job_id=$!;
  for ((try = 0; try < 600; try++)); do
    if grep -qs 'PASS' build/coverage/tests.txt; then
      break;
    fi;
    sleep 0.1;
  done;
  if ! pgrep -f "$program" > /dev/null; then
    report 'the tests never ran.';
  fi;
  kill -TERM -- "-$job_id";
  wait "$job_id";
  for ((try = 0; try < 50; try++)); do
    if ! pgrep -f "$program" > /dev/null; then
      return 0;
    fi;
    sleep 0.1;
  done;
  report 'the tests went on without the job.';
}

# It takes two seconds, whatever the machine.
case_a_slow_test() {
  export TEST_SECONDS=30;
  replace tests/main.c '#include <string.h>' $'#include <string.h>\n#include <time.h>';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  while (clock() < 2 * CLOCKS_PER_SEC) {\n  }';
  expect passes unit-tests;
  expect passes valgrind;
  TEST_SECONDS=1;
  expect fails unit-tests 'libexample.app still ran after 1 seconds, and was stopped.';
  for TEST_SECONDS in 0 1m 1.5; do
    expect_failures "$CHECKS" "TEST_SECONDS must be a whole number of seconds, such as 600: \"$TEST_SECONDS\".";
  done;
}

# The limit of the caller for a file, 20 MB, ends the program. The job shows the last 10 MB.
case_a_test_that_prints_for_ever() {
  local log_size=0;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  while (printf("PASS: this line comes again and again\\n") > 0) {\n  }';
  ulimit -f 20480;
  expect fails unit-tests 'Error: the tests failed.';
  log_size=$(wc -c < "$CASE_PATH/unit-tests.log");
  if [ "$log_size" -gt 100000 ]; then
    report "the log has $log_size bytes, and only the last 100 lines of the program belong into it.";
  fi;
}

# The first check fails, and many lines come after it. The log has the failed one in front of the
# last lines, and the file that it names has all of them.
case_a_failure_far_from_the_end() {
  local first_line='';
  replace tests/main.c 'sum == 5' 'sum == 6';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  failures += test_example_add();\n  for (int i = 0; i < 300; i++) {\n    printf("PASS: line %d\\n", i);\n  }';
  expect fails unit-tests 'the checks of the tests that failed, ';
  first_line=$(grep -nF 'FAIL: two numbers are added' "$CASE_PATH/unit-tests.log" | head -n 1 | cut -d: -f1);
  if [ "${first_line:-0}" -eq 0 ] || [ "$first_line" -gt "$(grep -nm 1 '^PASS: line ' "$CASE_PATH/unit-tests.log" | cut -d: -f1)" ]; then
    report 'the failed check does not stand in front of the last lines of the tests.';
  fi;
  expect_lines unit-tests 'PASS: line 150' 0;
  expect_lines unit-tests 'PASS: line 299' 1;
  if [ "$(grep -c '^PASS: line ' build/unit-tests/tests.txt)" -ne 300 ]; then
    report 'build/unit-tests/tests.txt does not have all lines of the tests.';
  fi;
}

# A name, the layout, a word and a risky call: each belongs to another script.
case_mistakes_for_four_scripts() {
  sed -i '/_CALLS=/d' .github/library.conf;
  add_file mistakes-for-four-scripts.c src/planted.c;
  expect fails unit-tests 'Error: 4 checks found something.';
  expect_lines unit-tests "Error: the names above don't follow the rule." 1;
  expect_lines unit-tests 'Error: the places above are not written the way the code style asks.' 1;
  expect_lines unit-tests 'Error: the words above need the American spelling' 1;
  expect_lines unit-tests 'Error: the calls above are risky.' 1;
}

# In a copy of this repository, with a case that stands still.
case_a_case_that_never_ends() {
  local copy_path="$CASE_PATH/copy";
  mkdir "$copy_path";
  cp -r "$REPOSITORY_PATH/example" "$REPOSITORY_PATH/scripts" "$REPOSITORY_PATH/tests" "$copy_path";
  cd "$copy_path" || exit 1;
  replace tests/self-test.sh $'\ncase_a_script_in_another_language() {' $'\ncase_it_stands_still() {\n  echo "the first line" > "$CASE_PATH/unit-tests.log";\n  sleep 100;\n}\n\ncase_a_script_in_another_language() {';
  CASE_SECONDS=10 tests/self-test.sh it_stands_still a_script_in_another_language > "$CASE_PATH/copy.log" 2>&1;
  if [ $? -ne 1 ]; then
    report 'a case that was stopped counts as passed.';
  fi;
  expect_lines copy 'FAIL: it_stands_still' 1;
  expect_lines copy '    It still ran after 10 seconds, and was stopped. The last line of unit-tests.log: the first line' 1;
  expect_lines copy 'PASS: a_script_in_another_language' 1;
  expect_lines copy '2 cases, 1 failed.' 1;
}

case_an_example_that_takes_all_the_memory() {
  export MEMORY_LIMIT=1;
  printf '%s\n' '```c' '#include <stdio.h>' '#include <stdlib.h>' '#include <string.h>' 'int main(void) {' '  for (unsigned i = 0; i < 1000; i++) {' \
    '    char *block = malloc(50000000);' '    memset(block, 1, 50000000);' '    printf("%d\n", block[i]);' '  }' '}' '```' >> README.md;
  expect_failures 'unit-tests' 'It had at most 1 GB of memory.';
  expect fails unit-tests 'crashed: exit code';
}

# The limit of the caller for the sanitizers, 500 MB, stays, and so does a lower one
# for the other jobs. The sanitizers look every 0.1 seconds, so the block is filled
# more than once. The last limit holds for the whole job, so the tools of the system need
# room under it: there the test asks for 3 GB, and writes only the first 800 MB. Valgrind
# would need more than 12 GB for such a block.
case_a_lower_memory_limit_of_the_caller() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  char *block = malloc(800000000);\n  for (int i = 0; i < 20 && block != NULL; i++) {\n    memset(block, i, 800000000);\n    printf("%d\\n", block[i]);\n  }\n  failures += check("a large block", block != NULL);\n  free(block);';
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures '';
  export ASAN_OPTIONS='hard_rss_limit_mb=500';
  export TSAN_OPTIONS='hard_rss_limit_mb=500';
  expect_failures 'sanitizers thread-sanitizer' 'hard rss limit exhausted (500Mb';
  unset ASAN_OPTIONS TSAN_OPTIONS;
  replace tests/main.c 'malloc(800000000)' 'malloc(3000000000)';
  expect passes coverage 'PASS: a large block';
  (
    ulimit -v 2800000;
    expect fails coverage 'FAIL: a large block';
  );
}

# The compiler writes down where it would look for a language: the machine's own
# folder, also when the tests have another one.
case_the_languages_of_the_tests() {
  local check='';
  local test_code='';
  test_code=$(cat "$REPOSITORY_PATH/tests/data/languages.c");
  replace tests/main.c '#include <limits.h>' $'#include <limits.h>\n#include <locale.h>';
  replace tests/main.c $'/**\n * Run every check.' "$test_code"$'\n\n/**\n * Run every check.';
  replace tests/main.c '  failures += test_example_add();' $'  failures += test_example_add();\n  failures += test_languages();';
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'echo "${LOCPATH:-the machine}" >> "$CASE_PATH/folders.txt";' 'exec gcc "$@"' > "$CASE_PATH/programs/compiler";
  chmod +x "$CASE_PATH/programs/compiler";
  export CC="$CASE_PATH/programs/compiler";
  echo 'TEST_LANGUAGES="ps_AF es_ES"' >> .github/library.conf;
  expect_failures '';
  for check in unit-tests sanitizers valgrind coverage; do
    expect_lines "$check" 'PASS: a comma in Spanish' 1;
    expect_lines "$check" 'PASS: a decimal sign of two bytes in Pashto' 1;
  done;
  if [ "$(sort -u "$CASE_PATH/folders.txt")" != 'the machine' ]; then
    report "the compiler has the languages of the tests.";
  fi;
}

# Without the setting, the tests have the languages of the machine.
case_the_languages_of_the_machine() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  const char *folder = getenv("LOCPATH");\n  bool is_same = folder != NULL && strcmp(folder, "/some/folder") == 0;\n  failures += check("the folder of the machine", is_same);';
  export LOCPATH=/some/folder;
  expect passes unit-tests 'PASS: the folder of the machine';
}

case_a_language_that_does_not_exist() {
  echo 'TEST_LANGUAGES="es_ES xx_XX"' >> .github/library.conf;
  expect_failures 'unit-tests sanitizers valgrind coverage' 'cannot build the language xx_XX';
  expect_lines valgrind 'set MEMORY_LIMIT to more' 0;
  sed -i 's/xx_XX/de_DE.utf8/' .github/library.conf;
  expect_failures "$CHECKS" 'TEST_LANGUAGES must hold';
}

case_a_macro_for_the_tests() {
  replace tests/main.c '  int failures = test_example_repeat();' $'#ifndef EXAMPLE_TEST_MACRO\n#error "the macro is missing"\n#endif\n  int failures = test_example_repeat();';
  expect fails unit-tests 'the macro is missing';
  echo 'TEST_DEFINES="EXAMPLE_TEST_MACRO"' >> .github/library.conf;
  expect_failures '';
}

# A mistake that only this warning finds, one after the other.
case_the_warnings() {
  local warning='';
  for warning in switch-enum switch-default format-signedness missing-variable-declarations strict-aliasing unused-macros trampolines; do
    cp "$REPOSITORY_PATH/tests/data/warnings/$warning.c" src/planted.c;
    if [ "$warning" = 'format-signedness' ]; then
      expect fails sanitizers '[-Werror=format=]';
    else
      expect fails sanitizers "[-Werror=$warning";
    fi;
  done;
}

# gcc finds it without a flag, at least on Ubuntu: a comment that shows the code in
# another order than the compiler reads it.
case_a_letter_that_turns_the_order() {
  printf 'int answer(void);\nint answer(void) {\n  /* \u202e no code \u202c */\n  return 1;\n}\n' > src/planted.c;
  expect fails sanitizers '[-Werror=bidi-chars=';
}

# What the library takes from the stack counts, and not what a test takes.
case_a_large_array_on_the_stack() {
  drop_license;
  add_file warnings/stack-usage.c tests/planted.c;
  expect_failures '';
  mv tests/planted.c src/;
  name_source src/planted.c;
  expect fails unit-tests '[-Werror=stack-usage=]';
  echo 'STRICT_WARNINGS="no"' >> .github/library.conf;
  expect passes unit-tests;
}

case_a_number_too_large_for_an_int() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  double large = strtod("1e10", NULL);\n  int number = (int)large;\n  printf("%d\\n", number);';
  expect_failures 'sanitizers' 'outside the range of representable values';
}

# gcc's part of the job passes, and clang's stops the program. The message has the last line.
case_an_address_made_from_null() {
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  const int *numbers = NULL;\n  size_t place = strtoul("3", NULL, 10);\n  const int *number = &numbers[place];\n  printf("%d\\n", number == NULL);';
  expect_failures 'sanitizers' 'the mistake comes after the last line that they printed: PASS: no memory gives NULL';
  expect_lines sanitizers 'PASS: no place for the sum is refused' 1;
  replace tests/main.c 'strtoul("3", NULL, 10)' 'strtoul("0", NULL, 10)';
  expect passes sanitizers "The tests passed with clang's check too.";
}

# Function to let the example's tests read a value that nobody set. It stands behind
# the first 4,096 bytes of its block.
#
# Usage:
#   add_value_that_nobody_set;
add_value_that_nobody_set() {
  printf '%s\n' '#include <stddef.h>' '#include "read_byte.h"' '' '/** {@inheritdoc} */' 'int read_byte(unsigned char *block, size_t index) {' '  return block[index];' '}' > tests/read_byte.c;
  printf '%s\n' '#ifndef READ_BYTE_H' '#define READ_BYTE_H' '' '#include <stddef.h>' '' '/**' ' * Read a byte.' ' */' 'int read_byte(unsigned char *block, size_t index);' '' '#endif // READ_BYTE_H' > tests/read_byte.h;
  replace tests/main.c '#include "malloc_wrapper.h"' $'#include "malloc_wrapper.h"\n#include "read_byte.h"';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  unsigned char *block = malloc(10000);\n  int byte = read_byte(block, 9000);\n  failures += check("the byte is 0", byte == 0);\n  free(block);';
}

case_a_value_that_nobody_set() {
  add_value_that_nobody_set;
  expect fails sanitizers 'FAIL: the byte is 0';
}

# They come on top of the job's own ones, and win where both say something.
case_the_sanitizer_options_of_the_caller() {
  add_value_that_nobody_set;
  export ASAN_OPTIONS='verbosity=1';
  expect fails sanitizers 'FAIL: the byte is 0';
  if ! grep -q 'AddressSanitizer' "$CASE_PATH/sanitizers.log"; then
    report 'the option of the caller is lost.';
  fi;
  export ASAN_OPTIONS='max_malloc_fill_size=4096';
  expect passes sanitizers;
}

# Function to let the example's tests start two threads that count together with a lock.
#
# Usage:
#   add_threads;
add_threads() {
  local test_code='';
  test_code=$(cat "$REPOSITORY_PATH/tests/data/threads.c");
  replace tests/main.c '#include <string.h>' $'#include <string.h>\n#include <threads.h>';
  replace tests/main.c $'/**\n * Run every check.' "$test_code"$'\n\n/**\n * Run every check.';
  replace tests/main.c '  failures += test_example_add();' $'  failures += test_example_add();\n  failures += test_threads();';
}

case_a_library_without_threads() {
  expect passes thread-sanitizer 'there is nothing to look at';
  expect_file absent build/thread-sanitizer;
}

case_two_threads_with_a_lock() {
  add_threads;
  expect_failures 'unit-tests thread-sanitizer' 'tests/main.c includes <threads.h>: set THREADS="yes" in library.conf.';
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures '';
  expect_lines thread-sanitizer 'PASS: two threads count together' 1;
}

# Another library starts the threads, so no file includes <threads.h>. A comment is no call.
case_threads_that_another_library_starts() {
  local starter='';
  cp tests/main.c "$CASE_PATH/main.c";
  for starter in unit_test_run_threads parallel_run; do
    cp "$CASE_PATH/main.c" tests/main.c;
    replace tests/main.c '  failures += test_example_add();' "  failures += test_example_add(); // Not $starter().";
    expect passes thread-sanitizer 'there is nothing to look at';
    replace tests/main.c " // Not $starter()." $'\n'"  failures += $starter(2);";
    expect fails thread-sanitizer "tests/main.c calls $starter(): set THREADS=\"yes\" in library.conf.";
    expect fails unit-tests "tests/main.c calls $starter(): set THREADS=\"yes\" in library.conf.";
  done;
}

# The two functions of thread_functions.c tell it when the system gives no thread.
case_threads_that_the_system_refuses() {
  local test_code='';
  test_code=$(cat "$REPOSITORY_PATH/tests/data/threads-that-fail.c");
  add_threads;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace .github/library.conf 'TEST_WRAPS="malloc"' 'TEST_WRAPS="malloc pthread_create pthread_join"';
  replace tests/main.c '#include <limits.h>' $'#include <errno.h>\n#include <limits.h>\n#include <pthread.h>';
  replace tests/main.c $'/**\n * Run every check.' "$test_code"$'\n\n/**\n * Run every check.';
  replace tests/main.c '  failures += test_threads();' $'  failures += test_threads();\n  failures += test_refused_threads();';
  expect passes thread-sanitizer 'PASS: a thread that ended wrongly gives no result';
  expect_lines thread-sanitizer 'PASS: no thread starts' 1;
}

# The sum can be right all the same, so no other job has to fail.
case_two_threads_without_a_lock() {
  add_threads;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c '    (void)mtx_lock(&shared->lock);' '';
  replace tests/main.c '    (void)mtx_unlock(&shared->lock);' '';
  expect fails thread-sanitizer 'WARNING: ThreadSanitizer: data race';
}

# The sanitizer doesn't know the lock of a stream either.
case_two_threads_with_the_lock_of_a_stream() {
  local lock='';
  add_threads;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c '#include <limits.h>' $'#define _POSIX_C_SOURCE 200809L\n\n#include <limits.h>';
  replace tests/main.c '(void)mtx_unlock(&shared->lock);' 'funlockfile(stdout);';
  cp tests/main.c "$CASE_PATH/main.c";
  for lock in 'flockfile(stdout);' $'while (ftrylockfile(stdout) != 0) {\n      thrd_yield();\n    }'; do
    cp "$CASE_PATH/main.c" tests/main.c;
    replace tests/main.c '(void)mtx_lock(&shared->lock);' "$lock";
    expect passes thread-sanitizer 'PASS: two threads count together';
  done;
}

case_a_thread_function_that_the_job_lacks() {
  add_threads;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c 'int second_end = thrd_join(second_thread, NULL);' 'int second_end = thrd_detach(second_thread);';
  expect fails thread-sanitizer 'calls thrd_detach(), which scripts/thread_functions.c';
}

case_a_kind_of_lock_that_the_job_lacks() {
  add_threads;
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c 'mtx_init(&shared.lock, mtx_plain)' 'mtx_init(&shared.lock, mtx_recursive)';
  expect fails thread-sanitizer 'knows only a mutex of the type mtx_plain';
}

# Function to change the source of libword, and to pin what comes out.
#
# Arguments:
#   $1 - The change, for sed.
#   $2 - The new tag.
#
# Usage:
#   change_libword 's/mtx_lock(&lock);//' v1.0.2;
change_libword() {
  local change=$1;
  local tag=$2;
  local pin_path="$CASE_PATH/pins/libword.git";
  sed -i "$change" "$pin_path/src/word.c";
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet --all -m 'Change the library';
  if [ $? -ne 0 ]; then
    report "this changes nothing in libword: $change";
  fi;
  git -C "$pin_path" tag "$tag";
  sed -i "s/^libword v[0-9.]*/libword $tag/" .github/deps.txt;
}

# The threads are in a library that a pin needs, and the library includes no <threads.h>.
case_the_threads_of_a_pin() {
  add_pin public;
  add_pin_that_needs_libword;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'LINK="-lline"';
  echo 'THREADS="yes"' >> .github/library.conf;
  cp "$REPOSITORY_PATH/tests/data/threads-in-a-pin.c" "$CASE_PATH/pins/libword.git/src/word.c";
  change_libword '' v1.0.1;
  expect passes thread-sanitizer;
  change_libword 's/mtx_lock(&lock)/flockfile(stdout)/; s/mtx_unlock(&lock)/funlockfile(stdout)/' v1.0.2;
  expect passes thread-sanitizer;
  change_libword 's/funlockfile(stdout);//; s/flockfile(stdout);//' v1.0.3;
  expect fails thread-sanitizer 'data race';
  change_libword 's/thrd_join(threads\[i\], NULL)/thrd_detach(threads[i])/' v1.0.4;
  expect fails thread-sanitizer 'calls thrd_detach(), which scripts/thread_functions.c';
}

# The C library gives NULL for it, and the tests of a library may ask for that.
case_a_request_that_no_memory_can_hold() {
  echo 'THREADS="yes"' >> .github/library.conf;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  size_t size = strtoull("4000000000000000000", NULL, 10);\n  char *block = malloc(size);\n  failures += check("no room for so much", block == NULL);\n  free(block);';
  expect passes thread-sanitizer 'PASS: no room for so much';
}

# At -O0 it finds all four leaks, and stops there. It names the open file twice: as
# a file, and as a block.
case_the_analyzer_at_its_first_level() {
  add_file leaks.c src/planted.c;
  expect fails analyzer '==> the analyzer at -O0';
  expect_lines analyzer 'error: leak of' 5;
  expect_lines analyzer '==> the analyzer at -O3' 0;
}

case_the_analyzer_at_its_second_level() {
  add_file null-behind-a-function.c src/planted.c;
  expect fails analyzer 'error: dereference of NULL';
  expect_lines analyzer '==> the analyzer at -O3' 1;
  echo 'ANALYZER_LEVEL="-O0"' >> .github/library.conf;
  expect passes analyzer;
  replace .github/library.conf '"-O0"' '"-O1 -O2"';
  expect fails analyzer 'error: dereference of NULL';
  replace .github/library.conf '"-O1 -O2"' '"-O0 fast"';
  expect fails analyzer 'ANALYZER_LEVEL must hold';
}

# At -O0 gcc knows less about a number, and must not warn for that.
case_a_text_that_fits() {
  add_file text-that-fits.c src/planted.c;
  expect passes analyzer;
  expect passes sanitizers;
}

case_code_the_analyzer_gives_up_on() {
  add_file too-complex.c src/planted.c;
  expect passes analyzer '[-Wanalyzer-too-complex]';
}

case_a_skipped_check() {
  leave_free_out;
  echo 'SKIPPED_CHECKS="sanitizers analyzer"' >> .github/library.conf;
  expect_failures 'valgrind';
  expect passes analyzer 'analyzer SKIPPED';
}

case_a_function_no_test_calls() {
  add_code include/example.h uncalled-function.h;
  add_code src/example.c uncalled-function.c;
  allow_ints example_add example_twice example_one;
  name_functions example_twice example_one;
  expect_failures 'coverage' '  src/example.c:73: never run: return number;';
  expect fails coverage '  include/example.h:53: never run: return 2 * number;';
  expect fails coverage 'the tests leave out the places above';
  # The two ways out of a condition that never ran count, and aren't listed.
  expect fails coverage 'src/example.c: lines 85.7% of 28, branches 88.8% of 18';
  expect fails coverage 'include/example.h: lines 0.0% of 2, no branches';
  expect fails coverage 'libexample: lines 80.0% of 30, branches 88.8% of 18';
  expect_lines coverage 'never run' 6;
  expect_lines coverage 'Places that no test runs' 1;
  # A static function that nothing calls counts too.
  replace src/example.c 'int example_one(int number) {' $'static int example_three(void) {\n  return 3;\n}\n\nint example_one(int number) {';
  expect fails coverage ': never run: return 3;';
}

case_a_condition_with_one_way() {
  local place='if (text_length > 0 && count > (SIZE_MAX - 1) / text_length) {';
  replace tests/main.c 'example_repeat("", 3)' 'example_repeat("abcde", 0)';
  expect_failures 'coverage' "  src/example.c:36: one way never taken: $place";
  expect fails coverage 'src/example.c: lines 100.0% of 24, branches 93.7% of 16';
  # A line of the list with a reason makes it known.
  echo "src/example.c | example_repeat | $place | the text is never empty" > .github/coverage.txt;
  expect passes 'coverage write';
  expect_failures '';
  expect passes coverage "  src/example.c:36: one way never taken: $place   (the text is never empty)";
  # The list must have a reason, with or without the last |.
  echo "src/example.c | example_repeat | $place |" > .github/coverage.txt;
  expect_failures 'coverage' ".github/coverage.txt:1: write the reason at the end, after a |: src/example.c | example_repeat | $place";
  echo "src/example.c | example_repeat | $place" > .github/coverage.txt;
  expect fails coverage ".github/coverage.txt:1: write the reason at the end, after a |: src/example.c | example_repeat | $place";
  expect_lines coverage "doesn't name" 0;
}

# The text of a place can hold what stands between the parts of the list.
case_a_known_place_with_a_bar() {
  local place='if ((first | second) == 12345) {';
  replace src/example.c '  *sum = first + second;' "  $place"$'\n    return 1;\n  }\n  *sum = first + second;';
  printf '%s\n' "src/example.c | example_add | $place | no test yet" 'src/example.c | example_add | return 1; | it needs | a rare sum' > .github/coverage.txt;
  expect passes 'coverage write';
  expect_failures '';
  expect passes coverage 'never run: return 1;   (it needs | a rare sum)';
  echo "src/example.c | example_add | $place" > .github/coverage.txt;
  expect fails coverage 'write the reason at the end';
  expect fails coverage '  src/example.c:81: never run: return 1;';
}

case_a_list_that_is_out_of_date() {
  printf '%s\n' '  # A comment.' '' 'src/example.c | example_add | *sum = first + second; | no test yet' > .github/coverage.txt;
  expect_failures 'coverage' '.github/coverage.txt:3: the tests run this place now. Remove the line: src/example.c | example_add | *sum = first + second; | no test yet';
  expect_lines coverage 'the code has no such line' 0;
  # The text, the function and the file are gone, and one line has no parts. The
  # second text only starts like a line of the code.
  printf '%s\n' 'src/example.c | example_add | *sum = first - second; | no test yet' 'src/example.c | example_add | *sum = first + second; // The sum. | no test yet' 'src/example.c | example_sum | return 1; | no test yet' 'src/other.c | example_add | return 1; | no test yet' 'return 1;' > .github/coverage.txt;
  # The job with the style check says it too, and both mean the same five lines.
  expect_failures 'unit-tests coverage' ': src/example.c | example_add | *sum = first - second; | no test yet';
  expect_lines unit-tests '.github/coverage.txt:' 5;
  expect fails coverage '.github/coverage.txt:1: the code has no such line. Remove it, or write it as <file> | <function> |';
  expect fails coverage ': src/example.c | example_sum | return 1; | no test yet';
  expect fails coverage ': src/other.c | example_add | return 1; | no test yet';
  expect fails coverage ': return 1;';
  expect_lines coverage 'the code has no such line' 5;
}

case_the_list_written_by_the_check() {
  local calls=$'  int failures = test_example_repeat();\n  int numbers = example_one(1);\n  numbers += example_one(2);\n  failures += check("two numbers", numbers == 3);';
  add_code include/example.h uncalled-function.h;
  replace include/example.h 'static inline int example_twice(int number)' 'static inline int example_double(int number)';
  add_code src/example.c uncalled-function.c;
  allow_ints example_add example_double example_one;
  name_functions example_double example_one;
  expect passes 'coverage write' '.github/coverage.txt has 6 place(s) now.';
  expect_content .github/coverage.txt 'include/example.h | example_double | static inline int example_double(int number) { | no test yet' 'include/example.h | example_double | return 2 * number; | no test yet' \
    'src/example.c | example_one | int example_one(int number) { | no test yet' 'src/example.c | example_one | if (number > 1) { | no test yet' \
    'src/example.c | example_one | return number; | no test yet' 'src/example.c | example_one | return number; | no test yet';
  expect_failures '';
  if ! grep -qF '# <file> | <function> |' .github/coverage.txt; then
    report "the list doesn't say what its lines hold.";
  fi;

  # Each of two equal lines of code needs a line of its own.
  sed -i '$d' .github/coverage.txt;
  expect fails coverage '  src/example.c:73: never run: return number;';
  expect_lines coverage 'never run: return number;' 2;

  # Written again, the list keeps its comments and its reasons, and drops what runs.
  sed -i 's/2 \* number; | no test yet/2 * number; | nobody calls it/; 1i # Our own words.' .github/coverage.txt;
  sed -i '2i \  # More of them.' .github/coverage.txt;
  replace tests/main.c '  int failures = test_example_repeat();' "$calls";
  expect passes 'coverage write' 'Removed from .github/coverage.txt: src/example.c | example_one | if (number > 1) { | no test yet';
  expect_content .github/coverage.txt 'include/example.h | example_double | static inline int example_double(int number) { | no test yet' 'include/example.h | example_double | return 2 * number; | nobody calls it';
  expect_failures '';
  if ! grep -qxF '# Our own words.' .github/coverage.txt || ! grep -qxF '  # More of them.' .github/coverage.txt; then
    report "the list lost a comment.";
  fi;

  # A library whose tests run everything needs no list.
  replace tests/main.c '  numbers += example_one(2);' $'  numbers += example_one(2);\n  numbers += example_double(0);';
  expect passes 'coverage write' "Every line and branch runs: .github/coverage.txt isn't needed.";
  expect_file absent .github/coverage.txt;
  expect_failures '';
}

# The header has a function in both sources of the tests; one of them calls it.
case_a_header_in_two_sources() {
  add_code include/example.h uncalled-function.h;
  add_code src/example.c uncalled-function.c;
  allow_ints example_add example_twice example_one;
  name_functions example_twice example_one;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  int numbers = example_twice(1);\n  numbers += example_one(1);\n  failures += check("two numbers", numbers == 3);';
  replace tests/greeting_main.c '  free(greeting);' $'  free(greeting);\n  int number = example_one(2);\n  if (number != 2) {\n    return EXIT_FAILURE;\n  }';
  expect_failures '';
  expect passes coverage 'libexample: lines 100.0% of 30, branches 100.0% of 18';
}

# Its tests run, and there is nothing to count.
case_a_library_without_code() {
  rm src/* include/example.h tests/greeting_main.c tests/malloc_wrapper.*;
  remove_readme_code;
  echo 'NAME="libexample"' > .github/library.conf;
  start_file tests/main.c;
  printf '%s\n' 'int main(void) {' '  return 0;' '}' >> tests/main.c;
  expect passes coverage 'libexample: no lines, no branches';
  expect passes 'coverage write' '.github/coverage.svg shows 100% now.';
  expect_file absent .github/coverage.txt;
}

# gcov only knows what was compiled, and no test compiles this header.
case_a_header_that_nothing_includes() {
  drop_license;
  allow_ints example_add example_double;
  name_functions example_double;
  start_file include/extra.h;
  printf '%s\n' '#ifndef EXTRA_H' '#define EXTRA_H' '/**' ' * Double a number.' ' *' ' * @param int number' ' *   The number.' ' *' ' * @return int' ' *   Twice the number.' ' */' 'static inline int example_double(int number) {' '  return 2 * number;' '}' '#endif // EXTRA_H' >> include/extra.h;
  expect_failures 'coverage' '  include/extra.h:18: never run: return 2 * number;';
  expect fails coverage 'include/extra.h: lines 0.0% of 2, no branches';
  # What gcov says about such a header is no news.
  expect_lines coverage 'header_' 0;
}

# A line ends at a line end only, as for the compiler.
case_a_form_feed_in_a_comment() {
  add_code src/example.c uncalled-function.c;
  add_code include/example.h uncalled-function.h;
  replace src/example.c '  // Refuse a sum' $'  // A form feed: \f. Refuse a sum';
  replace src/example.c '#include <stdlib.h>' $'#include <stdlib.h> // \f';
  expect fails coverage '  src/example.c:73: never run: return number;';
  expect_lines coverage 'never run: return number;' 2;
}

case_a_badge_that_is_out_of_date() {
  local message="this isn't the badge for";
  sed -i 's/100%</99%</g' .github/coverage.svg;
  expect_failures 'coverage' ".github/coverage.svg: $message 100%. Draw it with .github/build.sh coverage write";
  expect_lines coverage "$message" 1;
  rm .github/coverage.svg .github/language.svg;
  expect fails coverage ".github/coverage.svg: $message 100%.";
  expect fails coverage ".github/language.svg: $message C11.";
  expect passes 'coverage write' '.github/coverage.svg shows 100% now.';
  expect_picture .github/coverage.svg 'coverage: 100%' '#4c1' 104;
  expect_picture .github/language.svg 'C11' '#007ec6' 33;
  expect passes coverage;

  # The language is the standard of library.conf.
  echo 'C_STANDARD="gnu17"' >> .github/library.conf;
  expect fails coverage ".github/language.svg: $message GNU17.";
  expect passes 'coverage write' 'README.md: show the badge in the table below the title: ![GNU17](.github/language.svg)';
  expect_picture .github/language.svg 'GNU17' '#007ec6' 51;
  replace README.md '![C11]' '![GNU17]';
  expect_failures '';
}

# The color changes at 100% and at 90%. The example is too small for these
# numbers, so the case writes gcov's counts itself, for a source of 100 lines.
case_the_limits_of_the_colors() {
  local expected='';
  local ran_count='';
  local color='';
  local width='';
  local number=0;
  local count='';
  seq 100 > src/hundred.c;
  for expected in '100 #4c1 104' '99 #dfb317 97' '90 #dfb317 97' '89 #fe7d37 97' '7 #fe7d37 90'; do
    read -r ran_count color width <<< "$expected";
    printf '        -:    0:Source:%s\n' "$PWD/src/hundred.c" > "$CASE_PATH/counts.txt";
    for ((number = 1; number <= 100; number++)); do
      count='1';
      if [ "$number" -gt "$ran_count" ]; then
        count='#####';
      fi;
      printf '%9s:%5d:%d\n' "$count" "$number" "$number" >> "$CASE_PATH/counts.txt";
    done;
    "$REPOSITORY_PATH/scripts/coverage.sh" "$PWD" libexample c11 "$CASE_PATH/counts.txt" write > "$CASE_PATH/coverage.log" 2>&1;
    if [ $? -ne 0 ]; then
      report "coverage.sh fails for $ran_count of 100 lines.";
    fi;
    expect_picture .github/coverage.svg "coverage: $ran_count%" "$color" "$width";
  done;
}

# The forms of gcov's text that the example never gives: a part of a line that
# did not run, two functions on one line, three ways out of one, a line that
# starts like the one before or after it, and the same line in two functions
# and in two files.
case_the_text_of_gcov() {
  local differences='';
  sed "s#LIBRARY#$PWD#" "$REPOSITORY_PATH/tests/data/gcov-text.txt" > "$CASE_PATH/counts.txt";
  cp "$REPOSITORY_PATH/tests/data/gcov-list.txt" .github/coverage.txt;
  "$REPOSITORY_PATH/scripts/coverage.sh" "$PWD" libexample c11 "$CASE_PATH/counts.txt" > "$CASE_PATH/coverage.log" 2>&1;
  differences=$(diff "$REPOSITORY_PATH/tests/data/gcov-report.txt" "$CASE_PATH/coverage.log");
  if [ -n "$differences" ]; then
    report "coverage.sh reads gcov's text another way: $differences";
  fi;
}

case_a_readme_without_the_badges() {
  replace README.md '![coverage](.github/coverage.svg)' 'coverage';
  expect_failures 'coverage' 'README.md: show the badge in the table below the title: ![coverage](.github/coverage.svg)';
  expect_lines coverage 'show the badge' 1;
  rm README.md;
  expect fails coverage '![C11](.github/language.svg)';
  expect_lines coverage 'show the badge' 2;
}

# The badge has the lower one of two percentages, and a reason in the list never raises it.
case_the_number_of_the_badge() {
  replace tests/main.c 'example_repeat("", 3)' 'example_repeat("abcde", 0)';
  echo 'src/example.c | example_repeat | if (text_length > 0 && count > (SIZE_MAX - 1) / text_length) { | the text is never empty' > .github/coverage.txt;
  expect_failures 'coverage' ".github/coverage.svg: this isn't the badge for 93%.";
  expect_lines coverage "doesn't name" 0;
  expect passes 'coverage write' '.github/coverage.svg shows 93% now.';
  expect_picture .github/coverage.svg 'coverage: 93%' '#dfb317' 97;
  expect_failures '';
  # Here the lines have the lower one.
  add_code include/example.h uncalled-function.h;
  add_code src/example.c uncalled-function.c;
  expect passes 'coverage write' '.github/coverage.svg shows 80% now.';
  expect_picture .github/coverage.svg 'coverage: 80%' '#fe7d37' 97;
}

case_the_gcov_of_the_compiler() {
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'exec gcc "$@"' > "$CASE_PATH/programs/gcc-0";
  chmod +x "$CASE_PATH/programs/gcc-0";
  export CC="$CASE_PATH/programs/gcc-0";
  expect fails coverage 'programs/gcov-0 is not installed';
  printf '%s\n' '#!/bin/bash' 'echo called > "$CASE_PATH/gcov.txt";' 'exec gcov "$@"' > "$CASE_PATH/programs/gcov-0";
  chmod +x "$CASE_PATH/programs/gcov-0";
  expect passes coverage;
  expect_file present ../gcov.txt;
  # A gcov that can't read the counts must not count as one that found nothing.
  printf '%s\n' '#!/bin/bash' 'echo "a torn record" >&2;' 'exit 1' > "$CASE_PATH/programs/gcov-0";
  expect fails coverage 'gcov-0 cannot read what the tests ran';
  expect_lines coverage 'a torn record' 1;
  # Another gcov may write another text. Nothing counted is not the same as no code.
  printf '%s\n' '#!/bin/bash' 'echo "example.c | 16 | 1"' > "$CASE_PATH/programs/gcov-0";
  expect fails coverage 'gcov-0 shows no line of code. Its text may have another form';
  # A compiler with another name has the usual gcov.
  mv "$CASE_PATH/programs/gcc-0" "$CASE_PATH/programs/compiler";
  export CC="$CASE_PATH/programs/compiler";
  expect passes coverage;
}

# An entry whose line has changed, one of a function with another name, one of a file that is gone,
# one whose text stands in another function only, and one that isn't an entry. What the coverage job
# reads as the right line passes here too: a | in the line, a line in a header, and a function's own.
case_the_entries_of_the_coverage() {
  local list='.github/coverage.txt';
  local form="<file> | <function> | <the line's text> | <the reason>";
  local old_line='src/example.c | example_add | *sum = first - second; | no test yet';
  local old_function='src/example.c | example_sum | return EXAMPLE_OK; | no test yet';
  local old_file='src/other.c | example_add | return EXAMPLE_OK; | no test yet';
  local other_function='src/example.c | example_repeat | *sum = first + second; | no test yet';
  expect_no_report entries.sh;
  add_code src/example.c coverage-entries.c;
  cp "$REPOSITORY_PATH/tests/data/coverage-entries.h" include/coverage_entries.h;
  cp "$REPOSITORY_PATH/tests/data/coverage-entries.txt" "$list";
  expect_no_report entries.sh;
  printf '%s\n' "$old_line" "  $old_function" "$old_file" '# A comment | with | three marks | of these' "$other_function" '' 'return 1;' >> "$list";
  printf '%s\n' \
    "$list:10: example_add() has no line with this text. Write the line as it is now, or remove the entry: $old_line" \
    "$list:11: src/example.c has no function example_sum(). Name the one where the line stands now, or remove the entry: $old_function" \
    "$list:12: there is no file src/other.c. Name the one where the line stands now, or remove the entry: $old_file" \
    "$list:14: example_repeat() has no line with this text. Write the line as it is now, or remove the entry: $other_function" \
    "$list:16: write the entry as $form: return 1;" > "$CASE_PATH/expected.txt";
  expect_report entries.sh "$CASE_PATH/expected.txt";

  # A bracket without its partner hides the functions, and statements.sh names that place.
  echo '}' >> src/example.c;
  sed -i '/src\/example\.c/d' "$CASE_PATH/expected.txt";
  expect_report entries.sh "$CASE_PATH/expected.txt";
}

# The job says it before it builds anything, beside the other findings.
case_an_entry_of_the_coverage_without_its_line() {
  echo 'src/example.c | example_add | *sum = first - second; | no test yet' > .github/coverage.txt;
  expect fails unit-tests '.github/coverage.txt:1: example_add() has no line with this text.';
  expect_lines unit-tests 'the entries above name no line of the code any more' 1;
}

case_a_wrong_argument_of_the_coverage() {
  expect fails 'coverage wirte' 'coverage has one argument, write, and not "wirte"';
}

case_wrong_settings() {
  local settings='';
  settings=$(cat .github/library.conf);
  echo 'NMAE="libexample"' >> .github/library.conf;
  expect_failures "$CHECKS" 'unknown setting NMAE';
  echo "$settings" > .github/library.conf;
  replace .github/library.conf 'NAME="libexample"' '';
  expect_failures "$CHECKS" 'NAME must hold';
  echo 'NAME=libexample' >> .github/library.conf;
  expect fails unit-tests 'cannot read the line: NAME=libexample';
  printf '%s\n' "$settings" 'THREADS="2"' > .github/library.conf;
  expect_failures "$CHECKS" 'THREADS must be "yes" or "no"';
  rm .github/library.conf;
  expect fails unit-tests 'there is no';
}

case_a_workflow_with_another_commit() {
  sed -i 's/release\.yml@0/release.yml@1/' .github/workflows/release.yml;
  expect_failures "$CHECKS" 'the workflow with the checks names commit 0000000000000000000000000000000000000000, but a workflow calls';
}

# The build.sh of a library from before v2.1.0 names the commit itself.
case_an_older_build_script() {
  sed -i "s/^COMMIT=.*/COMMIT='0000000000000000000000000000000000000000';/" .github/build.sh;
  expect passes unit-tests;
  sed -i "s/^COMMIT='0/COMMIT='1/" .github/build.sh;
  expect fails unit-tests '.github/build.sh names commit 1000000000000000000000000000000000000000, but a workflow calls';
}

case_no_workflow_with_the_checks() {
  sed -i 's/@0000000000000000000000000000000000000000/@v2/' .github/workflows/unit-tests.yml;
  expect fails unit-tests 'no workflow in .github/workflows calls checks.yml of c-library-ci at a commit.';
}

# A script of the library has the compiler, the flags, the folders and the functions of the jobs.
case_a_script_of_the_library() {
  expect passes unit-tests;
  mkdir .github/checks;
  printf '%s\n' 'printf "%s\n" "#include <example.h>" "int main(void) { int sum = 0; return example_add(2, 3, &sum) != 0 || sum != 5; }" > "$BUILD_PATH/small.c";' \
    '"$COMPILER" "${COMPILE_FLAGS[@]}" -Iinclude -o "$BUILD_PATH/small.app" "$BUILD_PATH/small.c" -Lbin -lexample "${LINK_FLAGS[@]}" || fail "small.c did not compile.";' \
    'LD_LIBRARY_PATH=bin "$BUILD_PATH/small.app" && echo "It got $# words: $*.";' > .github/checks/small.sh;
  expect passes 'run .github/checks/small.sh one two' 'It got 2 words: one two.';
  expect passes 'run .github/checks/small.sh' 'libexample: run passed.';

  # Its message ends the job, and so does a last command that fails.
  echo 'fail "the small check found something.";' > .github/checks/small.sh;
  expect fails 'run .github/checks/small.sh' 'Error: the small check found something.';
  echo 'false;' > .github/checks/small.sh;
  expect fails 'run .github/checks/small.sh' 'Error: .github/checks/small.sh failed.';

  # Nothing but a script of the library.
  expect fails run 'There is no script "" in .github/.';
  expect fails 'run .github/checks/other.sh' 'There is no script ".github/checks/other.sh" in .github/.';
  expect fails 'run .github/../src/example.c' 'run needs a script of the library';
}

case_an_unknown_job() {
  expect fails unit-test 'unknown job "unit-test"';
}

# A wrong name for a case of this test, behind a right one.
case_an_unknown_case() {
  local log_file="$CASE_PATH/report.log";
  if "$REPOSITORY_PATH/tests/self-test.sh" an_unknown_job case_a_leak > "$log_file" 2>&1; then
    report "the self-test passes for a case that it doesn't have.";
  fi;
  if ! grep -qxF 'Error: there is no case with the name case_a_leak.' "$log_file"; then
    report "the self-test doesn't name the case that it doesn't have.";
  fi;
}

# Function to put a sleep before the one of the system. It doesn't wait, and writes down
# how long it was asked to. Then it runs a command, as if something had changed meanwhile.
#
# Arguments:
#   $1 - The command; without it, nothing changes.
#
# Usage:
#   write_down_pauses;
write_down_pauses() {
  local command=${1:-};
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'echo "$1" >> "$CASE_PATH/pauses.txt";' "$command" > "$CASE_PATH/programs/sleep";
  chmod +x "$CASE_PATH/programs/sleep";
  export PATH="$CASE_PATH/programs:$PATH";
}

# Function to compare the pauses since write_down_pauses() with the right ones.
#
# Arguments:
#   $1 - The pauses in seconds, with a space between them.
#
# Usage:
#   expect_pauses '5 20 60';
expect_pauses() {
  local expected=$1;
  local pauses='';
  pauses=$(paste -s -d ' ' "$CASE_PATH/pauses.txt");
  if [ "$pauses" != "$expected" ]; then
    report "the pauses are: $pauses; expected: $expected.";
  fi;
}

# Function to compare how often git tried something with the right number.
#
# Arguments:
#   $1 - The number of tries.
#   $2 - A line that git writes into the log of the unit tests once for each failed try.
#
# Usage:
#   expect_tries 4 '^fatal: remote error: ';
expect_tries() {
  local expected=$1;
  local line_pattern=$2;
  local try_count=0;
  try_count=$(grep -c -- "$line_pattern" "$CASE_PATH/unit-tests.log");
  if [ "$try_count" -ne "$expected" ]; then
    report "git tried $try_count times; expected: $expected.";
  fi;
}

case_a_pin() {
  add_pin public;
  expect_failures '';
  # The built pins are kept, and built again when the file changes.
  rm -rf "$CASE_PATH/pins";
  expect passes unit-tests;
  echo '# Another line.' >> .github/deps.txt;
  write_down_pauses;
  expect fails unit-tests 'cannot clone libword at v1.0.0: 4 tries in ';
  expect_pauses '5 20 60';
  expect_tries 4 '^fatal: .* does not appear to be a git repository$';
}

# The pin can be cloned again after the second pause.
case_a_pin_that_is_refused_for_a_moment() {
  add_pin public;
  mv "$CASE_PATH/pins" "$CASE_PATH/later";
  write_down_pauses 'if [ "$1" -eq 20 ]; then mv "$CASE_PATH/later" "$CASE_PATH/pins"; fi;';
  expect passes unit-tests;
  expect_pauses '5 20';
}

# A pin with a function that C11 doesn't have. It passes in a library that has more
# than C11 too, and is built again when that ends.
case_a_pin_that_is_no_plain_c11() {
  local pin_path="$CASE_PATH/pins/libword.git";
  add_pin public;
  replace "$pin_path/src/word.c" 'malloc(word_internal_size(word))' 'strdup(word)';
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet --all -m 'Copy a word with strdup()';
  git -C "$pin_path" tag --force v1.0.0 > /dev/null;
  echo 'C_STANDARD="gnu17"' >> .github/library.conf;
  expect passes unit-tests;
  sed -i '/^C_STANDARD=/d' .github/library.conf;
  expect fails unit-tests 'libword v1.0.0 does not compile with -std=c11.';
}

# Function to put one more commit on the branch next of libword, after add_pin(). The first one
# begins the branch. There, word_copy() writes a sign before each word.
#
# Arguments:
#   $1 - The sign.
#
# Usage:
#   move_next '+';
move_next() {
  local sign=$1;
  local pin_path="$CASE_PATH/pins/libword.git";
  git -C "$pin_path" checkout --quiet -B next;
  sed -i -E "s/^    (copy\\[0\\] = '.'; )?strcpy\\(copy.*/    copy[0] = '$sign'; strcpy(copy + 1, word);/; s/strlen\\(word\\) \\+ [12]/strlen(word) + 2/" "$pin_path/src/word.c";
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet --all -m "Write $sign before each word";
  # Whoever clones the library gets main.
  git -C "$pin_path" checkout --quiet --detach v1.0.0;
}

# The newest commit of a branch, and not a tag. The log names it, because the branch moves while the
# text of deps.txt stays the same.
case_a_pin_of_the_branch_next() {
  local pin_path="$CASE_PATH/pins/libword.git";
  local commit='';
  add_pin public;
  replace tests/greeting_main.c '  free(word);' $'  printf("%s\\n", word);\n  free(word);';
  replace .github/deps.txt 'libword v1.0.0 public' 'libword next public';
  # A tag with this name is no branch.
  git -C "$pin_path" tag next;
  expect fails unit-tests 'libword has no branch next, and .github/deps.txt asks for it: name a release.';
  git -C "$pin_path" tag --delete next > /dev/null;
  move_next '+';
  commit=$(git -C "$pin_path" rev-parse next);
  sed -i 's/^hello hello $/+hello \n+hello +hello /' tests/expected/greeting.txt;
  expect passes unit-tests "==> pin libword next (${commit:0:8})";
  # The same commit is built once.
  expect passes unit-tests;
  expect_lines unit-tests '==> pin' 0;
  move_next '-';
  commit=$(git -C "$pin_path" rev-parse next);
  expect fails unit-tests "==> pin libword next (${commit:0:8})";
  sed -i 's/+hello/-hello/g' tests/expected/greeting.txt;
  expect passes unit-tests;
  # A private library needs its token for the question already.
  replace .github/deps.txt 'libword next public' 'libword next private';
  expect fails unit-tests 'libword is private: set GH_TOKEN';
  expect_lines unit-tests '==> pin' 0;
  replace .github/deps.txt 'libword next private' 'libword next public';
  # Nobody knows which commit is the newest one.
  mv "$CASE_PATH/pins" "$CASE_PATH/later";
  write_down_pauses 'if [ "$1" -eq 60 ]; then mv "$CASE_PATH/later" "$CASE_PATH/pins"; fi;';
  expect passes unit-tests 'Warning: cannot ask libword for its branch next. The next try is in 5 seconds.';
  expect_pauses '5 20 60';
  mv "$CASE_PATH/pins" "$CASE_PATH/gone";
  expect fails unit-tests 'cannot ask libword for its branch next: 4 tries in ';
}

# What moves may not reach main or a release. A pull request into next may use it, and so may a
# machine of one's own.
case_the_branch_next_and_a_release() {
  local refused='the lines above ask for the branch next, and';
  local job='';
  # A library without pins has no such file.
  GITHUB_REF=refs/heads/main expect passes unit-tests;
  expect_lines unit-tests 'No such file' 0;
  add_pin public;
  move_next '+';
  printf '%s\n' '# libword next public' 'libword next public' > .github/deps.txt;
  replace tests/greeting_main.c '  free(word);' $'  word[0] = 0;\n  free(word);';
  sed -i 's/^hello hello $/+hello +hello /' tests/expected/greeting.txt;
  expect passes unit-tests;
  GITHUB_BASE_REF=next GITHUB_REF=refs/pull/1/merge expect passes unit-tests;
  GITHUB_REF=refs/heads/next expect passes unit-tests;
  for job in $CHECKS 'attach v1.0.0'; do
    GITHUB_BASE_REF=main GITHUB_REF=refs/pull/1/merge expect fails "$job" "$refused this pull request goes into main.";
    expect_lines "${job%% *}" '.github/deps.txt:2:libword next public' 1;
  done;
  GITHUB_REF=refs/heads/main expect fails unit-tests "$refused this is main.";
  GITHUB_REF=refs/tags/v1.0.0 expect fails unit-tests "$refused this is a release.";
  expect fails 'attach v1.0.0' "$refused this is a release.";
  # A job that is left out, and a prefix, change nothing.
  echo 'SKIPPED_CHECKS="valgrind"' >> .github/library.conf;
  GITHUB_REF=refs/heads/main expect fails valgrind "$refused this is main.";
  DEV_PREFIX="$CASE_PATH/prefix" GITHUB_REF=refs/heads/main expect fails unit-tests "$refused this is main.";
  # A tag may go everywhere.
  printf '%s\n' '# next' '#libword next public' 'libword v1.0.0 public' > .github/deps.txt;
  sed -i 's/+hello +hello /hello hello /' tests/expected/greeting.txt;
  GITHUB_REF=refs/heads/main expect passes unit-tests;
  echo 'libnext v1.0.0 public' >> .github/deps.txt;
  write_down_pauses;
  GITHUB_REF=refs/heads/main expect fails unit-tests 'cannot clone libnext at v1.0.0: 4 tries in ';
}

# A branch is no tag: a pin of it would move without a word.
case_a_pin_of_another_branch() {
  add_pin public;
  git -C "$CASE_PATH/pins/libword.git" branch newest;
  replace .github/deps.txt 'libword v1.0.0 public' 'libword newest public';
  write_down_pauses;
  expect fails unit-tests 'cannot clone libword at newest: 4 tries in ';
}

# Function to let only the tests use libword, after add_pin().
#
# Usage:
#   keep_pin_for_the_tests;
keep_pin_for_the_tests() {
  sed -i 's/^libword v[0-9.]* public$/& tests/' .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'TEST_LINK="-lword"';
}

# Function to make a second repository, after add_pin(): libline v2.0.0, whose
# line_copy() calls word_copy(). The greeting test then calls line_copy().
#
# Usage:
#   add_pin_that_needs_libword;
add_pin_that_needs_libword() {
  local pin_path="$CASE_PATH/pins/libline.git";
  git clone --quiet "$CASE_PATH/pins/libword.git" "$pin_path" 2> /dev/null;
  rm "$pin_path"/include/word.h "$pin_path"/src/word.c;
  printf '%s\n' '#ifndef LINE_H' '#define LINE_H' 'char *line_copy(const char *line);' '#endif /* LINE_H */' > "$pin_path/include/line.h";
  printf '%s\n' '#include <word.h>' '#include "../include/line.h"' 'char* line_copy(const char *line) {' '  return word_copy(line);' '}' > "$pin_path/src/line.c";
  git -C "$pin_path" add --all;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add the library';
  git -C "$pin_path" tag v2.0.0;
  replace tests/greeting_main.c '#include <word.h>' '#include <line.h>';
  replace tests/greeting_main.c 'word_copy(' 'line_copy(';
}

# The library links libline only, and libline needs libword.
case_a_pin_that_needs_another() {
  add_pin public;
  add_pin_that_needs_libword;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'LINK="-lline"';
  expect_failures '';
}

# Function to release libline again with pins of its own, after add_pin_that_needs_libword(), and
# to pin that release.
#
# Arguments:
#   $1    - The new tag of libline.
#   $2... - The lines of its deps.txt.
#
# Usage:
#   release_libline v2.0.1 'libword v1.10.0 public';
release_libline() {
  local tag=$1;
  local pin_path="$CASE_PATH/pins/libline.git";
  shift;
  mkdir -p "$pin_path/.github";
  printf '%s\n' "$@" > "$pin_path/.github/deps.txt";
  git -C "$pin_path" add --all;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Change the pins';
  git -C "$pin_path" tag "$tag";
  sed -i -E "s/^libline (v[0-9.]*|next)/libline $tag/" .github/deps.txt;
}

# Function to pin another release of libword, which is the same commit under a new tag.
#
# Arguments:
#   $1 - The tag.
#
# Usage:
#   pin_libword v1.9.0;
pin_libword() {
  local tag=$1;
  git -C "$CASE_PATH/pins/libword.git" tag --force "$tag" v1.0.0 > /dev/null;
  sed -i -E "s/^libword (v[0-9.]*|next)/libword $tag/" .github/deps.txt;
}

# A pin has pins of its own. The library names each of them too, with that release or a later one
# of the same main version. Nothing is built before that is known.
case_the_pins_of_a_pin() {
  local job='';
  add_pin public;
  add_pin_that_needs_libword;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'LINK="-lline"';
  # Without it, one job builds nothing, and so fetches no pin.
  echo 'THREADS="yes"' >> .github/library.conf;
  # The same release, and lines that don't count: a comment, an empty one, a library for the pin's
  # tests, and a branch.
  release_libline v2.0.1 '#libgone v1.0.0 public' '' 'libword v1.0.0 public' 'libcheck v9.0.0 public tests' 'libother next public';
  expect passes unit-tests '==> pin libline v2.0.1';
  # libword has no pins, and no file for them.
  expect_lines unit-tests 'No such file' 0;
  # 9 is less than 10, and "9" stands behind "10".
  pin_libword v1.9.0;
  release_libline v2.0.2 'libword v1.10.0 public';
  for job in $CHECKS; do
    expect fails "$job" 'Error: deps.txt: libline v2.0.2 needs libword v1.10.0 or later, and this library pins libword v1.9.0.';
    expect_lines "$job" '==> pin' 0;
  done;
  pin_libword v1.10.0;
  expect passes unit-tests;
  # The third number counts when the second one is the same, and only then.
  release_libline v2.0.3 'libword v1.10.2 public';
  expect fails unit-tests 'libline v2.0.3 needs libword v1.10.2 or later, and this library pins libword v1.10.0.';
  pin_libword v1.9.5;
  expect fails unit-tests 'libline v2.0.3 needs libword v1.10.2 or later, and this library pins libword v1.9.5.';
  pin_libword v1.10.2;
  expect passes unit-tests;
  pin_libword v1.11.0;
  expect passes unit-tests;
  # Another main version may lack what the pin calls, also a later one.
  pin_libword v2.11.3;
  expect fails unit-tests 'Error: deps.txt: libline v2.0.3 needs libword v1.10.2 or a later release of version 1, and this library pins libword v2.11.3.';
  pin_libword v0.11.3;
  expect fails unit-tests 'libline v2.0.3 needs libword v1.10.2 or a later release of version 1, and this library pins libword v0.11.3.';
  expect_lines unit-tests '==> pin' 0;
  # In the third number too, 9 is less than 10, and "9" stands behind "10".
  release_libline v2.0.5 'libword v1.10.9 public';
  pin_libword v1.10.10;
  expect passes unit-tests;
  release_libline v2.0.6 'libword v1.10.10 public';
  pin_libword v1.10.9;
  expect fails unit-tests 'libline v2.0.6 needs libword v1.10.10 or later, and this library pins libword v1.10.9.';
  # A library that this one doesn't name at all. The pin that needs it stands above it.
  pin_libword v1.0.0;
  release_libline v2.0.4 'libword v1.0.0 public' 'libgone v1.2.3 private';
  expect fails unit-tests 'Error: deps.txt: libline v2.0.4 needs libgone v1.2.3 or later, and this library pins no libgone.';
  expect_lines unit-tests '==> pin' 0;
  printf '%s\n' 'libline v2.0.4 public' 'libword v1.0.0 public' > .github/deps.txt;
  expect fails unit-tests 'libline v2.0.4 needs libgone v1.2.3 or later, and this library pins no libgone.';
  printf '%s\n' 'libword v1.0.0 public' 'libline v2.0.4 public' > .github/deps.txt;
}

# The branch next has no version, so nothing is compared with it: as the tag of the pin, in the
# pin's file, and in the library's.
case_the_pins_of_a_pin_and_the_branch_next() {
  local line_path="$CASE_PATH/pins/libline.git";
  add_pin public;
  add_pin_that_needs_libword;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'LINK="-lline"';
  # The library's pin is a branch, and the release that libline needs is far away.
  release_libline v2.0.1 'libword v9.0.0 public';
  expect fails unit-tests 'libline v2.0.1 needs libword v9.0.0 or a later release of version 9, and this library pins libword v1.0.0.';
  git -C "$CASE_PATH/pins/libword.git" branch next v1.0.0;
  replace .github/deps.txt 'libword v1.0.0 public' 'libword next public';
  expect passes unit-tests '==> pin libline v2.0.1';
  # The pin is a branch itself, and it needs a library that nobody names.
  release_libline v2.0.2 'libword v1.0.0 public' 'libgone v1.0.0 public';
  expect fails unit-tests 'libline v2.0.2 needs libgone v1.0.0 or later, and this library pins no libgone.';
  git -C "$line_path" branch next v2.0.2;
  replace .github/deps.txt 'libline v2.0.2 public' 'libline next public';
  expect passes unit-tests '==> pin libline next';
  # A tag that is no release is compared with nothing either, in both files. With a 0 before
  # another digit, it would be an octal number for the shell.
  release_libline v2.0.3 'libword 9.0 public' 'libgone newest public';
  expect passes unit-tests '==> pin libline v2.0.3';
  release_libline v2.0.4 'libword v1.10.2 public';
  pin_libword v1.08.9;
  expect passes unit-tests '==> pin libword v1.08.9';
  expect_lines unit-tests 'value too great' 0;
}

# Function to let the library use a function of a pin, after add_pin().
#
# Arguments:
#   $1 - The pin's name, without lib.
#
# Usage:
#   use_pin word;
use_pin() {
  local pin=$1;
  start_file src/label.h;
  printf '%s\n' '#ifndef LABEL_H' '#define LABEL_H' '' '/**' ' * Give a label.' ' *' ' * @return char*' ' *   The label; the caller frees it.' ' */' 'char* example_internal_label(void);' '' '#endif // LABEL_H' >> src/label.h;
  start_file src/label.c;
  printf '%s\n' "#include <$pin.h>" '#include "label.h"' '' '/** {@inheritdoc} */' 'char* example_internal_label(void) {' "  return ${pin}_copy(\"label\");" '}' >> src/label.c;
  name_source src/label.c;
}

# A pin whose header has all that the library uses, in functions that are static inline. LINK doesn't
# name it, and nothing loads it. A program needs it only when a public header includes its header.
case_a_header_of_a_pin_that_nothing_links() {
  add_pin public;
  replace .github/library.conf 'LINK="-lword"' '';
  replace tests/greeting_main.c '#include <word.h>' '';
  replace tests/greeting_main.c 'char *word = word_copy("hello ");' 'char word[] = "hello ";';
  replace tests/greeting_main.c $'  free(word);\n' '';
  replace src/example.c '#include <string.h>' $'#include <string.h>\n#include <word.h>';
  replace src/example.c '  // Allocate the result' $'  char mark[2];\n  word_write(mark, "a");\n  if (mark[0] != \'a\') {\n    return NULL;\n  }\n\n  // Allocate the result';
  drop_license;
  expect_failures coverage 'the tests leave out the places above';
  if readelf --dynamic --wide bin/libexample.so | grep -q 'NEEDED.*libword'; then
    report 'bin/libexample.so loads libword.so.';
  fi;
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n#include <word.h>';
  expect fails unit-tests 'README.md: name libword on a line with a link to it and its version, 1.0.0: a program';
}

# The README names the libraries that a program needs too, with the versions of deps.txt.
case_the_requirements_of_a_library() {
  local missing='README.md: name libword on a line with a link to it and its version, 1.0.0: a program';
  local wrong='README.md:10: write 1.0.0 for libword, and no other version on this line: .github/deps.txt names this one.';
  local place='It repeats a text and adds two numbers.';
  local link='[libword](https://example.invalid/libword#installation)';
  drop_license;
  add_pin public;
  use_pin word;
  expect fails unit-tests "$missing";
  # Neither a link without a version nor the row of another library is enough.
  replace README.md "$place" "$place"$'\n\n'"| $link |"$'\n''| [libwords](https://example.invalid/libwords) | 1.0.0 |';
  expect fails unit-tests "$missing";
  replace README.md "$link" "$link | 0.9.0";
  expect fails unit-tests "$wrong";
  # A row whose version was only changed in one of two places.
  replace README.md '| 0.9.0' '| [1.0.0](https://example.invalid/releases/tag/v0.9.0)';
  expect fails unit-tests "$wrong";
  replace README.md 'v0.9.0' 'v1.0.0';
  expect passes unit-tests;
  # The branch next has no version yet, so any one will do. The link has to be there.
  git -C "$CASE_PATH/pins/libword.git" branch next;
  replace .github/deps.txt 'libword v1.0.0 public' 'libword next public';
  replace README.md "$link" 'libword';
  expect fails unit-tests 'README.md: name libword on a line with a link to it and a version: a program';
  replace README.md '| libword | [1.0.0](https://example.invalid/releases/tag/v1.0.0)' "| $link";
  expect fails unit-tests 'README.md: name libword on a line with a link to it and a version: a program';
  replace README.md "| $link |" "| $link | 0.1.0 |";
  expect passes unit-tests;
  # Without the file, nobody can compare the versions, and a library may have no README.
  rm README.md;
  expect passes unit-tests;
}

# A link to a release names its version twice. The row of a library that only the build needs has such
# a link too, and no program asks for it.
case_the_links_to_releases() {
  local place='It repeats a text and adds two numbers.';
  local text='README.md:10: the text of a link says 3.0.0, and the link goes to 1.0.0 of libword: write one version in both.';
  local pinned='README.md:10: write 1.0.0 for libword, and not 0.9.0: .github/deps.txt names this one.';
  drop_license;
  add_pin public;
  replace README.md "$place" "$place"$'\n\n''| libword | [1.0.0](https://example.invalid/libword/releases/tag/v1.0.0) or later |';
  expect passes unit-tests;
  replace README.md '[1.0.0]' '[3.0.0]';
  expect fails unit-tests "$text";
  expect_lines unit-tests 'README.md:10:' 1;
  # Both places are old.
  replace README.md '[3.0.0](https://example.invalid/libword/releases/tag/v1.0.0)' '[0.9.0](https://example.invalid/libword/releases/tag/v0.9.0)';
  expect fails unit-tests "$pinned";
  # A text without a version has nothing to compare, but the address has.
  replace README.md '[0.9.0]' '[an early release]';
  expect fails unit-tests "$pinned";
  replace README.md 'v0.9.0' 'v1.0.0';
  expect passes unit-tests;
  # The branch next has no version, and the two places still have to be the same.
  git -C "$CASE_PATH/pins/libword.git" branch next;
  replace .github/deps.txt 'libword v1.0.0 public' 'libword next public';
  replace README.md '[an early release](https://example.invalid/libword/releases/tag/v1.0.0)' '[0.9.0](https://example.invalid/libword/releases/tag/v0.9.0)';
  expect passes unit-tests;
  replace README.md '[0.9.0]' '[3.0.0]';
  expect fails unit-tests 'README.md:10: the text of a link says 3.0.0, and the link goes to 0.9.0 of libword';
  # A line with two links, of which the second one is wrong, to a library that nobody pins.
  replace README.md '[3.0.0](https://example.invalid/libword/releases/tag/v0.9.0)' '[v0.9.0](https://example.invalid/libword/releases/tag/v0.9.0), [libgone 2.0.1](https://example.invalid/libgone/releases/tag/v2.0.0)';
  expect fails unit-tests 'README.md:10: the text of a link says 2.0.1, and the link goes to 2.0.0 of libgone';
  expect_lines unit-tests 'README.md:10:' 1;
  replace README.md 'libgone 2.0.1' 'libgone 2.0.0';
  expect passes unit-tests;
}

# A line that is wrong for a program is said once, and not again because of its link.
case_a_requirement_with_a_wrong_link() {
  drop_license;
  add_pin public;
  use_pin word;
  replace README.md 'It repeats a text and adds two numbers.' $'It repeats a text and adds two numbers.\n\n| [libword](https://example.invalid/libword#installation) | [3.0.0](https://example.invalid/libword/releases/tag/v1.0.0) |';
  expect fails unit-tests 'README.md:10: write 1.0.0 for libword, and no other version on this line: .github/deps.txt names this one.';
  expect_lines unit-tests 'README.md:10:' 1;
  replace README.md '[3.0.0]' '[1.0.0]';
  expect passes unit-tests;
}

# Function to run requirements.sh alone, and to check that it says what it cannot read.
#
# Arguments:
#   $1    - What the script says.
#   $2... - Its arguments.
#
# Usage:
#   expect_unread README.md README.md .github/deps.txt build/deps/unit-tests bin/libexample.so;
expect_unread() {
  local expected="requirements.sh: cannot read $1.";
  local output='';
  local status=0;
  shift;
  output=$("$REPOSITORY_PATH/scripts/requirements.sh" "$@" 2> /dev/null);
  status=$?;
  if [[ "$status" -ne 2 || "$output" != "$expected" ]]; then
    report "requirements.sh ended with $status and said '$output' instead of '$expected'";
  fi;
}

# A check that cannot read its files does not pass, and does not call the README wrong.
case_the_requirements_that_nobody_can_read() {
  local pins='build/deps/unit-tests';
  local programs="$CASE_PATH/programs";
  add_pin public;
  expect passes unit-tests;
  expect_unread 'missing.md' missing.md .github/deps.txt "$pins" bin/libexample.so;
  expect_unread 'missing.txt' README.md missing.txt "$pins" bin/libexample.so;
  expect_unread 'the folder of the built pins, missing' README.md .github/deps.txt missing bin/libexample.so;
  expect_unread 'missing.so' README.md .github/deps.txt "$pins" missing.so;
  expect_unread 'missing.h' README.md .github/deps.txt "$pins" missing.h;
  # A file that is no library.
  expect_unread 'what README.md loads' README.md .github/deps.txt "$pins" README.md;
  # A readelf that cannot say what a library loads.
  mkdir "$programs";
  printf '%s\n' '#!/bin/bash' 'if [ "$1" = "--dynamic" ]; then' '  exit 1;' 'fi;' "exec $(command -v readelf) \"\$@\"" > "$programs/readelf";
  chmod +x "$programs/readelf";
  PATH="$programs:$PATH" expect_unread 'what bin/libexample.so loads' README.md .github/deps.txt "$pins" bin/libexample.so;
  PATH="$programs:$PATH" expect fails unit-tests 'cannot compare the README with .github/deps.txt.';
}

# The library loads libline only, and libline loads libword.
case_the_requirements_of_a_requirement() {
  add_pin public;
  add_pin_that_needs_libword;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  replace .github/library.conf 'LINK="-lword"' 'LINK="-lline"';
  use_pin line;
  expect fails unit-tests 'README.md: name libline on a line with a link to it and its version, 2.0.0';
  expect_lines unit-tests 'README.md: name libword on a line with a link to it and its version, 1.0.0' 1;
  # The folder of DEV_PREFIX says which libraries are loaded too.
  mkdir "$CASE_PATH/prefix";
  cp -r build/deps/unit-tests/lib build/deps/unit-tests/include "$CASE_PATH/prefix/";
  export DEV_PREFIX="$CASE_PATH/prefix";
  expect fails unit-tests 'README.md: name libline on a line with a link to it and its version, 2.0.0';
  expect_lines unit-tests 'README.md: name libword' 1;
}

# A program compiles what a public header includes. A header that only a source includes is
# compiled into the library.
case_the_requirements_of_the_headers() {
  add_pin public;
  replace src/example.c '#include <limits.h>' $'#include <word.h>\n#include <limits.h>';
  expect passes unit-tests;
  replace src/example.c $'#include <word.h>\n' '';
  replace include/example.h '#include <stddef.h>' $'#include <word.h>\n#include <stddef.h>';
  expect fails unit-tests 'README.md: name libword on a line with a link to it and its version, 1.0.0';
}

# LINK names a library that only the tests use, and this gcc links everything that it is told
# to, as many do. The library doesn't load it, so a program doesn't need it.
case_a_requirement_that_nothing_uses() {
  add_pin public;
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'exec gcc -Wl,--no-as-needed "$@"' > "$CASE_PATH/programs/compiler";
  chmod +x "$CASE_PATH/programs/compiler";
  export CC="$CASE_PATH/programs/compiler";
  expect passes unit-tests;
}

# A source and a header of the tests include it. The library is built without it, and
# a program that uses the installed library links nothing else.
case_a_library_for_the_tests() {
  drop_license;
  add_pin public;
  keep_pin_for_the_tests;
  start_file tests/words.h;
  printf '%s\n' '#ifndef WORDS_H' '#define WORDS_H' '' '#include <word.h>' '' '/**' ' * How to print the longest word.' ' */' '#define LONGEST_WORD_FORMAT WORD_FORMAT' '' '/**' ' * The longest word.' ' */' 'extern const char *const longest_word;' '' '#endif // WORDS_H' >> tests/words.h;
  start_file tests/words.c;
  printf '%s\n' '#include <word.h>' '#include "words.h"' '' '/** {@inheritdoc} */' 'const char *const longest_word = WORD_FORMAT;' >> tests/words.c;
  expect_failures '';
  expect_lines coverage 'cannot open data file' 0;
  if readelf -d bin/libexample.so | grep 'libword' || nm bin/libexample.a | grep 'word_'; then
    report "the library's own files name libword.";
  fi;
  export PREFIX="$CASE_PATH/prefix";
  expect passes install;
  printf '%s\n' '#include <example.h>' 'int main(void) {' '  int sum = 0;' '  return example_add(1, 2, &sum);' '}' > "$CASE_PATH/program.c";
  gcc -I"$PREFIX/include" -L"$PREFIX/lib" -o "$CASE_PATH/program" "$CASE_PATH/program.c" -lexample > "$CASE_PATH/program.log" 2>&1;
  if [ $? -ne 0 ] || ! LD_LIBRARY_PATH="$PREFIX/lib" "$CASE_PATH/program" >> "$CASE_PATH/program.log" 2>&1; then
    report "a program can't use the library without libword: $(cat "$CASE_PATH/program.log")";
  fi;

  # What each step says when it fails.
  replace tests/words.h '#include <word.h>' '#include <words_of_nobody.h>';
  expect fails unit-tests 'a header does not compile on its own';
  expect fails sanitizers 'the tests did not compile';
  replace tests/words.h '#include <words_of_nobody.h>' '#include <word.h>';
  sed -i '/^TEST_LINK=/d' .github/library.conf;
  expect fails sanitizers 'the tests did not link';
}

# The library must not include it, neither in a source nor in a header.
case_a_library_for_the_tests_in_a_source() {
  add_pin public;
  keep_pin_for_the_tests;
  replace src/example.c '#include <limits.h>' $'#include <word.h>\n#include <limits.h>';
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures "$CHECKS" 'word.h';
  expect_lines unit-tests 'word.h: No such file or directory' 1;
  expect fails sanitizers 'the library did not compile for its tests';
}

# Function to give the example a second library, which only tests need. It uses the first one.
#
# Usage:
#   add_test_library;
add_test_library() {
  drop_license;
  start_file include/example_counter.h;
  printf '%s\n' '#ifndef EXAMPLE_COUNTER_H' '#define EXAMPLE_COUNTER_H' '' '#include <stddef.h>' '' '/**' ' * Count the letters of a text that is repeated.' ' *' \
    ' * @param const char *text' ' *   The text.' ' * @param size_t count' ' *   How many times to repeat it.' ' *' ' * @return size_t' ' *   The letters; 0 when the text is NULL.' ' */' \
    'size_t example_counter_letters(const char *text, size_t count);' '' '#endif // EXAMPLE_COUNTER_H' >> include/example_counter.h;
  start_file src/example_counter.c;
  printf '%s\n' '#include <stdlib.h>' '#include <string.h>' '#include "../include/example.h"' '#include "../include/example_counter.h"' '' '/** {@inheritdoc} */' \
    'size_t example_counter_letters(const char *text, size_t count) {' '  char *repeated = example_repeat(text, count);' '  if (repeated == NULL) {' '    return 0;' '  }' \
    '  size_t letters = strlen(repeated);' '  free(repeated);' '  return letters;' '}' >> src/example_counter.c;
  echo 'TEST_LIBRARY="example_counter*.h example_counter.c"' >> .github/library.conf;
  echo 'Its tests can link `libexample_test.so.1` or `libexample_test.a`.' >> README.md;
  name_functions example_counter_letters;
  replace tests/main.c '#include "../include/example.h"' $'#include "../include/example.h"\n#include "../include/example_counter.h"';
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  size_t letters = example_counter_letters("ab", 3);\n  failures += check("the letters of a text", letters == 6);\n  letters = example_counter_letters(NULL, 3);\n  failures += check("no letters without a text", letters == 0);';
}

# Function to check which of the two libraries has a function.
#
# Arguments:
#   $1 - "has" or "lacks".
#   $2 - The library.
#   $3 - The function.
#
# Usage:
#   expect_function lacks bin/libexample.so example_counter_letters;
expect_function() {
  local expected=$1;
  local library_file=$2;
  local name=$3;
  local found='lacks';
  if nm --defined-only "$library_file" | grep -q " T $name\$"; then
    found='has';
  fi;
  if [ "$found" != "$expected" ]; then
    report "$library_file $found $name(); expected: $expected.";
  fi;
}

# Two libraries of one repository. A program of the first one gets nothing of the second one.
case_a_library_for_tests_beside_the_library() {
  export PREFIX="$CASE_PATH/prefix";
  add_test_library;
  expect_failures '';
  expect_function lacks bin/libexample.so example_counter_letters;
  expect_function lacks bin/libexample.a example_counter_letters;
  expect_function has bin/libexample_test.so example_counter_letters;
  expect_function has bin/libexample_test.a example_counter_letters;
  expect_function lacks bin/libexample_test.so example_repeat;
  expect passes install;
  expect_file present ../prefix/lib/libexample_test.so;
  expect_file present ../prefix/lib/libexample_test.a;
  expect_file present ../prefix/include/example_counter.h;
  prepare_release;
  expect_attached 'v1.2.3 bin/libexample.so.1 bin/libexample.a bin/libexample_test.so.1 bin/libexample_test.a';
  sed -i 's/libexample_test\.so\.1/libexample_test.so/' README.md;
  expect fails 'attach v1.2.3' 'README.md: name libexample_test.so.1: a release gets this file, and without its name nobody installs it.';
  rm bin/libexample_test.so.1;
  expect fails install 'there is no bin/libexample_test.so.1: run';

  # An example of the README can use both.
  replace README.md 'if (text == NULL) {' 'if (text == NULL || example_counter_letters("hello ", 2) != 12) {';
  replace README.md '#include <example.h>' $'#include <example.h>\n#include <example_counter.h>';
  replace README.md 'It repeats a text and adds two numbers.' $'It repeats a text and adds two numbers.\n\n```bash\ngcc -o my_program my_program.c -lexample\n```';
  expect fails unit-tests 'links none of the examples';
  replace README.md 'my_program.c -lexample' 'my_program.c -lexample_test -lexample';
  expect passes unit-tests;
}

case_a_library_that_needs_its_library_for_tests() {
  add_test_library;
  replace src/example.c '#include "../include/example.h"' $'#include "../include/example.h"\n#include "../include/example_counter.h"';
  expect fails unit-tests 'src/example.c: it includes example_counter.h, which TEST_LIBRARY names.';
  expect fails unit-tests 'belongs to libexample_test';
}

# What the second library takes of the first one has to be public, and its functions stand in its own
# headers.
case_a_library_for_tests_with_a_hidden_need() {
  add_test_library;
  start_file src/label.h;
  printf '%s\n' '#ifndef LABEL_H' '#define LABEL_H' '' '#include <stddef.h>' '' '/**' ' * Give a number.' ' *' ' * @return size_t' ' *   The number.' ' */' 'size_t example_internal_number(void);' '' '#endif // LABEL_H' >> src/label.h;
  start_file src/label.c;
  printf '%s\n' '#include "label.h"' '' '/** {@inheritdoc} */' 'size_t example_internal_number(void) {' '  return 0;' '}' >> src/label.c;
  expect passes unit-tests;
  replace src/example_counter.c '#include "../include/example_counter.h"' $'#include "../include/example_counter.h"\n#include "label.h"';
  replace src/example_counter.c '    return 0;' '    return example_internal_number();';
  expect fails unit-tests 'example_internal_number';
  expect_lines unit-tests 'the shared library did not link' 1;
  replace src/example_counter.c '    return example_internal_number();' '    return 0;';
  replace .github/library.conf 'example_counter.c"' 'example_counter.c label.c"';
  replace src/label.c '#include "label.h"' $'#include "../include/example.h"\n#include "label.h"';
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n\n/**\n * Give a number.\n *\n * @return size_t\n *   The number.\n */\nsize_t example_number(void);';
  replace src/label.c 'size_t example_internal_number(void) {' $'size_t example_number(void) {\n  return example_internal_number();\n}\n\n/** {@inheritdoc} */\nsize_t example_internal_number(void) {';
  name_functions example_number;
  expect fails unit-tests 'libexample_test.so: a program sees example_number, which no header of include/ declares for this library.';
}

case_the_files_of_a_library_for_tests() {
  local setting='TEST_LIBRARY="example_counter*.h example_counter.c"';
  add_test_library;
  replace .github/library.conf "$setting" 'TEST_LIBRARY="include/example_counter.h"';
  expect fails unit-tests 'TEST_LIBRARY must hold files of include/ and src/ without their folder';
  replace .github/library.conf 'TEST_LIBRARY="include/example_counter.h"' 'TEST_LIBRARY="example_counter.h example_counters.c"';
  expect fails unit-tests 'TEST_LIBRARY names example_counters.c, and neither include/ nor src/ has such a file.';
  replace .github/library.conf 'example_counters.c"' 'example_counter.c example_counters.c"';
  expect fails unit-tests 'TEST_LIBRARY names example_counters.c, and neither include/ nor src/ has such a file.';
  replace .github/library.conf 'example_counter.c example_counters.c"' 'example_counter.h"';
  expect fails unit-tests 'it needs a header of include/ and a source of src/';
  replace .github/library.conf 'example_counter.h example_counter.h"' 'example_counter.c"';
  expect fails unit-tests 'it needs a header of include/ and a source of src/';
  replace .github/library.conf 'TEST_LIBRARY="example_counter.c"' 'TEST_LIBRARY="example_counter.h *.c"';
  expect fails unit-tests 'and the library keeps a source too';
}

# A header of the second library may use a library that only the tests have. No program needs that one.
case_a_library_for_tests_that_needs_a_library_for_tests() {
  add_test_library;
  add_pin public;
  keep_pin_for_the_tests;
  name_functions example_counter_word;
  start_file include/example_counter_words.h;
  printf '%s\n' '#ifndef EXAMPLE_COUNTER_WORDS_H' '#define EXAMPLE_COUNTER_WORDS_H' '' '#include <word.h>' '' '#endif // EXAMPLE_COUNTER_WORDS_H' >> include/example_counter_words.h;
  replace include/example_counter_words.h '#endif // EXAMPLE_COUNTER_WORDS_H' $'/**\n * Copy a word.\n *\n * @return char*\n *   The word, which the caller frees.\n */\nstatic inline char* example_counter_word(void) {\n  return word_copy("word");\n}\n\n#endif // EXAMPLE_COUNTER_WORDS_H';
  replace tests/greeting_main.c 'char *word = word_copy("hello ");' $'char *word = example_counter_word();\n  free(word);\n  word = word_copy("hello ");';
  replace tests/greeting_main.c '#include <word.h>' $'#include <word.h>\n#include "../include/example_counter_words.h"';
  expect_failures '';
}

# Whoever links the second library needs what it loads.
case_the_requirements_of_a_library_for_tests() {
  add_test_library;
  add_pin public;
  use_pin word;
  replace .github/library.conf 'example_counter.c"' 'example_counter.c label.c"';
  expect fails unit-tests 'README.md: name libword on a line with a link to it and its version, 1.0.0: a program';
  replace README.md 'It repeats a text and adds two numbers.' $'It repeats a text and adds two numbers.\n\n| [libword](https://example.invalid/libword#installation) | 1.0.0 |';
  expect passes unit-tests;
}

# A pinned library with a library for tests. It is built only when TEST_LINK names it, and the
# library's own code never finds its header.
case_a_pin_with_a_library_for_tests() {
  local pin_path="$CASE_PATH/pins/libword.git";
  add_pin public;
  mkdir "$pin_path/.github";
  printf '%s\n' 'NAME="libword"' 'TEST_LIBRARY="word_counter.h word_counter.c"' > "$pin_path/.github/library.conf";
  printf '%s\n' '#ifndef WORD_COUNTER_H' '#define WORD_COUNTER_H' '#include "word.h"' 'int word_counter_letters(const char *word);' '#endif' > "$pin_path/include/word_counter.h";
  printf '%s\n' '#include <stdlib.h>' '#include <string.h>' '#include "../include/word_counter.h"' 'int word_counter_letters(const char *word) {' '  char *copy = word_copy(word);' \
    '  int letters = (copy == NULL) ? 0 : (int)strlen(copy);' '  free(copy);' '  return letters;' '}' > "$pin_path/src/word_counter.c";
  git -C "$pin_path" add .;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add a library for tests';
  git -C "$pin_path" tag v1.1.0;
  sed -i 's/^libword v1.0.0/libword v1.1.0/' .github/deps.txt;

  # Nobody asks for it.
  expect passes unit-tests;
  expect_lines unit-tests 'libword_test' 0;
  expect_file absent build/deps/unit-tests/include/word_counter.h;
  expect_file absent build/deps/unit-tests/tests/include/word_counter.h;
  expect_function lacks build/deps/unit-tests/lib/libword.so word_counter_letters;

  # The tests ask for it, and the pins are built again.
  echo 'TEST_LINK="-lword_test"' >> .github/library.conf;
  replace tests/greeting_main.c '#include <word.h>' $'#include <word.h>\n#include <word_counter.h>';
  replace tests/greeting_main.c 'char *greeting = example_repeat(word, 2);' $'char *greeting = (word_counter_letters(word) == 6) ? example_repeat(word, 2) : NULL;';
  expect_failures '';
  expect_lines unit-tests '==> pin libword_test v1.1.0, only for the tests' 1;
  expect_file present build/deps/unit-tests/tests/lib/libword_test.so;
  expect_function lacks build/deps/unit-tests/tests/lib/libword_test.so word_copy;

  # The library's own code can't use it.
  replace src/example.c '#include <limits.h>' $'#include <word_counter.h>\n#include <limits.h>';
  expect fails unit-tests 'word_counter.h: No such file or directory';
}

case_a_library_for_the_tests_in_a_header() {
  add_pin public;
  keep_pin_for_the_tests;
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n#include <word.h>';
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures "$CHECKS" 'word.h';
  expect_lines unit-tests 'word.h: No such file or directory' 1;
  expect fails unit-tests 'a header does not compile on its own';
}

# A library for the tests can need another one of either kind. The library's own ones
# can't need one of the tests.
case_libraries_for_the_tests_that_need_another() {
  add_pin public;
  add_pin_that_needs_libword;
  replace .github/library.conf 'LINK="-lword"' 'TEST_LINK="-lline"';
  echo 'libline v2.0.0 public tests' >> .github/deps.txt;
  expect_failures '';
  replace .github/deps.txt 'libword v1.0.0 public' 'libword v1.0.0 public tests';
  expect passes unit-tests;
  replace .github/deps.txt 'libline v2.0.0 public tests' 'libline v2.0.0 public';
  expect fails unit-tests 'libline v2.0.0 does not compile';
}

# Its header for the analyzer counts for the tests too.
case_a_leak_behind_a_library_for_the_tests() {
  add_pin public;
  add_analyzer_header word_analyzer.h;
  keep_pin_for_the_tests;
  expect passes analyzer '==> word_analyzer.h takes the place of word.h';
  replace tests/greeting_main.c 'char *word = word_copy("hello ");' $'char *word = word_copy("lost");\n  word = word_copy("hello ");';
  expect fails analyzer 'leak of';
}

case_a_leak_through_a_pin() {
  add_pin public;
  replace tests/greeting_main.c 'char *word = word_copy("hello ");' $'char *word = word_copy("lost");\n  word = word_copy("hello ");';
  expect fails sanitizers 'word_copy';
  expect fails valgrind 'word_copy';
}

# The same leak without the header and with it.
case_a_leak_behind_a_pin() {
  add_pin public;
  lose_a_word '#include <word.h>';
  expect passes analyzer;
  expect_lines analyzer 'takes the place of' 0;
  expect_file absent build/analyzer/include;
  add_analyzer_header word_analyzer.h;
  expect fails analyzer 'leak of';
  expect_lines analyzer '==> word_analyzer.h takes the place of word.h' 1;
}

# Function to change libword, and to pin its new version.
#
# Arguments:
#   $1 - The new version. The old one is the one that .github/deps.txt has.
#   $2 - The command that changes it, in its folder.
#
# Usage:
#   change_pin v1.2.0 'git rm --quiet include/word_analyzer.h';
change_pin() {
  local pin_path="$CASE_PATH/pins/libword.git";
  (cd "$pin_path" && eval "$2") || report "libword can't be changed with: $2";
  git -C "$pin_path" add .;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Change the library';
  git -C "$pin_path" tag "$1";
  sed -i "s/^libword v[0-9.]*/libword $1/" .github/deps.txt;
}

# Function to let libword show its functions behind a macro, also those that word_pair.h uses, and to
# pin that version.
#
# Usage:
#   add_analyzer_functions;
add_analyzer_functions() {
  local include_path="$CASE_PATH/pins/libword.git/include";
  cp "$REPOSITORY_PATH/tests/data/word_analyzer.h" "$include_path/word_analyzer_functions.h";
  sed -i 's/WORD_ANALYZER_H/WORD_ANALYZER_FUNCTIONS_H/' "$include_path/word_analyzer_functions.h";
  sed -i 's/^char\* word_copy(.*/#ifdef WORD_FOR_ANALYZER\n#include "word_analyzer_functions.h"\n#else\n&\n#endif/' "$include_path/word.h";
  printf '%s\n' '#ifndef WORD_PAIR_H' '#define WORD_PAIR_H' '#include "word.h"' 'static inline char* word_copy_second(const char *first, const char *second) {' \
    '  return word_copy((second == NULL) ? first : second);' '}' '#endif' > "$include_path/word_pair.h";
  add_analyzer_header word_analyzer.h;
}

# A leak behind another header of the library, which includes word.h from its own folder. A header in
# the place of word.h never reaches it, and the macro does.
case_a_leak_behind_another_header() {
  add_pin public;
  add_analyzer_functions;
  expect passes analyzer '==> WORD_FOR_ANALYZER shows the functions of word_analyzer_functions.h';
  expect_lines analyzer 'takes the place of' 0;
  expect_file absent build/analyzer/include;
  lose_a_word '#include <word_pair.h>';
  replace src/example.c 'word_copy("lost")' 'word_copy_second("found", "lost")';
  expect fails analyzer 'leak of';
}

# The same for a library that only the tests use.
case_a_leak_behind_another_header_for_the_tests() {
  add_pin public;
  add_analyzer_functions;
  keep_pin_for_the_tests;
  expect passes analyzer '==> WORD_FOR_ANALYZER shows the functions of word_analyzer_functions.h';
  replace tests/greeting_main.c '#include <word.h>' '#include <word_pair.h>';
  replace tests/greeting_main.c 'char *word = word_copy("hello ");' $'char *word = word_copy_second("found", "lost");\n  word = word_copy_second("hello ", NULL);';
  expect fails analyzer 'leak of';
}

# The library needs no word_analyzer.h for that. The macro can stand in a longer condition, and in any
# header of the library but the two for the analyzer. When none asks for it, it would change nothing,
# and the log would say something else.
case_a_macro_for_the_analyzer() {
  add_pin public;
  add_analyzer_functions;
  change_pin v1.2.0 'git rm --quiet include/word_analyzer.h';
  expect passes analyzer '==> WORD_FOR_ANALYZER shows the functions of word_analyzer_functions.h';
  lose_a_word '#include <word_pair.h>';
  replace src/example.c 'word_copy("lost")' 'word_copy_second("found", "lost")';
  expect fails analyzer 'leak of';
  change_pin v1.3.0 "sed -i 's/^#ifdef WORD_FOR_ANALYZER/#if defined(__GNUC__) \&\& defined(WORD_FOR_ANALYZER)/' include/word.h";
  expect fails analyzer 'leak of';
  # Two other macros, a comment behind them, and one of its own.
  change_pin v1.4.0 "sed -i 's/defined(WORD_FOR_ANALYZER)/(defined(WORD_FOR_ANALYZERS) || defined(MY_WORD_FOR_ANALYZER)) \/\/ WORD_FOR_ANALYZER/; 1i /** WORD_FOR_ANALYZER */' include/word.h";
  expect fails analyzer 'brings word_analyzer_functions.h, but no other header of it asks for WORD_FOR_ANALYZER.';
  change_pin v1.5.0 "sed -i '1i #ifdef WORD_FOR_ANALYZER\n#endif' include/word_analyzer_functions.h";
  expect fails analyzer 'brings word_analyzer_functions.h, but no other header of it asks for WORD_FOR_ANALYZER.';
  # Another header alone asks for it.
  change_pin v1.6.0 "sed -i '1i #ifdef WORD_FOR_ANALYZER\n#endif' include/word_pair.h";
  expect passes analyzer '==> WORD_FOR_ANALYZER shows the functions of word_analyzer_functions.h';
}

# No other job sees the header, and a sound library passes with it. Without a pin,
# the job doesn't look for one.
case_an_analyzer_header() {
  expect passes analyzer;
  expect_lines analyzer 'No such file' 0;
  add_pin public;
  add_analyzer_header word_analyzer.h;
  expect_failures '';
  expect_lines analyzer 'takes the place of' 1;
  expect_lines sanitizers 'takes the place of' 0;
  expect_file present build/analyzer/include/word.h;
}

# Two libraries, and a leak behind each. libline is libword under another name.
case_two_analyzer_headers() {
  local pin_path="$CASE_PATH/pins/libline.git";
  add_pin public;
  add_analyzer_header word_analyzer.h;
  git clone --quiet "$CASE_PATH/pins/libword.git" "$pin_path" 2> /dev/null;
  sed -i 's/word/line/g; s/WORD/LINE/g' "$pin_path"/include/*.h "$pin_path"/src/word.c;
  mv "$pin_path/include/word.h" "$pin_path/include/line.h";
  mv "$pin_path/include/word_analyzer.h" "$pin_path/include/line_analyzer.h";
  mv "$pin_path/src/word.c" "$pin_path/src/line.c";
  git -C "$pin_path" add --all;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add the library';
  git -C "$pin_path" tag v2.0.0;
  echo 'libline v2.0.0 public' >> .github/deps.txt;
  sed -i 's/^LINK="-lword"/LINK="-lword -lline"/' .github/library.conf;
  expect passes analyzer '==> line_analyzer.h takes the place of line.h';
  lose_a_word $'#include <line.h>\n#include <word.h>';
  expect fails analyzer 'leak of';
  replace src/example.c 'word_copy("lost")' 'line_copy("lost")';
  expect fails analyzer 'leak of';
  expect_lines analyzer 'takes the place of' 2;
}

case_an_analyzer_header_without_its_partner() {
  add_pin public;
  add_analyzer_header words_analyzer.h;
  expect fails analyzer 'brings words_analyzer.h, but no words.h';
}

# The header includes <stdlib.h>. It must not come before the source's own #define,
# which decides whether <stdio.h> shows fdopen().
case_an_analyzer_header_and_posix() {
  add_pin public;
  add_analyzer_header word_analyzer.h;
  start_file tests/open_number.c;
  printf '%s\n' '#define _POSIX_C_SOURCE 200809L' '#include <stdio.h>' '#include <word.h>' 'FILE *open_number(int number);' 'FILE *open_number(int number) {' \
    '  return fdopen(number, "r");' '}' >> tests/open_number.c;
  expect passes analyzer 'word_analyzer.h takes the place of word.h';
}

# The leak isn't seen in a file that doesn't include the header. README.md says so.
case_a_leak_behind_a_declaration() {
  add_pin public;
  add_analyzer_header word_analyzer.h;
  lose_a_word 'char* word_copy(const char *word);';
  expect passes analyzer;
}

case_a_private_pin_without_a_token() {
  add_pin private;
  echo 'THREADS="yes"' >> .github/library.conf;
  expect_failures "$CHECKS" 'libword is private: set GH_TOKEN';
}

case_a_token_the_tests_must_not_see() {
  add_pin private;
  export GH_TOKEN=not-a-token;
  export OWN_TOKEN=not-a-token-too;
  replace tests/main.c '  int failures = test_example_repeat();' $'  int failures = test_example_repeat();\n  const char *token = getenv("GH_TOKEN");\n  failures += check("no token", token == NULL);\n  token = getenv("OWN_TOKEN");\n  failures += check("no token of its own", token == NULL);';
  expect passes unit-tests 'PASS: no token of its own';
  expect_lines unit-tests 'PASS: no token' 2;
  expect passes sanitizers 'PASS: no token of its own';
  if grep -rqF not-a-token build bin "$CASE_PATH/unit-tests.log" "$CASE_PATH/sanitizers.log"; then
    report "the token is in a file.";
  fi;
}

case_a_wrong_line_in_the_pins() {
  add_pin public;
  echo 'libword v1.0.0' >> .github/deps.txt;
  expect fails unit-tests 'each line holds a library, its tag, public or private, and "tests"';
  sed -i 's/^libword v1.0.0$/libword v1.0.0 public test/' .github/deps.txt;
  expect fails unit-tests 'only the tests use it: libword v1.0.0 public test';
  sed -i 's/ public test$/ public tests too/' .github/deps.txt;
  expect fails unit-tests 'only the tests use it: libword v1.0.0 public tests too';
}

case_the_pins_from_a_folder() {
  add_pin public;
  expect passes unit-tests;
  mkdir "$CASE_PATH/prefix";
  cp -r build/deps/unit-tests/lib build/deps/unit-tests/include "$CASE_PATH/prefix/";
  rm -rf build "$CASE_PATH/pins";
  export DEV_PREFIX="$CASE_PATH/prefix";
  expect_failures '';
  expect_file absent build/deps;
}

# There the libraries for the tests have a folder of their own.
case_the_pins_for_the_tests_from_a_folder() {
  add_pin public;
  keep_pin_for_the_tests;
  expect passes unit-tests;
  mkdir -p "$CASE_PATH/prefix/tests";
  cp -r build/deps/unit-tests/tests/lib build/deps/unit-tests/tests/include "$CASE_PATH/prefix/tests/";
  rm -rf build "$CASE_PATH/pins";
  export DEV_PREFIX="$CASE_PATH/prefix";
  expect_failures '';
  replace src/example.c '#include <limits.h>' $'#include <word.h>\n#include <limits.h>';
  expect fails unit-tests 'word.h: No such file or directory';
}

case_the_environment_does_not_count() {
  mkdir -p "$CASE_PATH/other";
  echo '#error "from the environment"' > "$CASE_PATH/other/limits.h";
  export CPATH="$CASE_PATH/other";
  export LONGEST_FUNCTION=1;
  expect_failures '';
}

# This gcc hardens nothing by itself, so what the files have comes from the flags. It
# writes the flags for the stack into them, and the two functions are in the file when
# the other checks are on.
case_the_hardened_files() {
  local library_file='';
  local symbol='';
  drop_license;
  add_file copy-of-any-length.c src/count.c;
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'exec gcc -U_FORTIFY_SOURCE -fno-stack-protector -fno-stack-clash-protection -Wl,-z,norelro -Wl,-z,lazy "$@"' > "$CASE_PATH/programs/compiler";
  chmod +x "$CASE_PATH/programs/compiler";
  export CC="$CASE_PATH/programs/compiler";
  expect passes unit-tests;
  for library_file in bin/libexample.so bin/libexample.a; do
    for symbol in __memcpy_chk __stack_chk_fail; do
      if ! readelf --symbols --wide "$library_file" | grep -q " UND $symbol"; then
        report "$library_file does not call $symbol().";
      fi;
    done;
    if ! readelf --debug-dump=info "$library_file" | grep -q 'DW_AT_producer.* -fstack-clash-protection'; then
      report "$library_file is compiled without -fstack-clash-protection.";
    fi;
  done;
}

# Function to check that a shared library calls its own functions directly, and exports none
# that is only for its own files.
#
# Arguments:
#   $1 - The library.
#   $2 - The prefix of its functions.
#
# Usage:
#   expect_direct_calls bin/libexample.so example;
expect_direct_calls() {
  local library_file=$1;
  local prefix=$2;
  if ! nm -D --defined-only "$library_file" | grep -q " T ${prefix}_"; then
    report "$library_file does not export its public functions.";
  fi;
  if nm -D "$library_file" | grep "_internal_"; then
    report "$library_file exports a function that is only for its own files.";
  fi;
  if readelf --relocs --wide "$library_file" | grep " ${prefix}_"; then
    report "$library_file calls a function of its own through the table.";
  fi;
  if ! readelf --debug-dump=info "$library_file" | grep -q 'DW_AT_producer.* -fno-semantic-interposition'; then
    report "$library_file is compiled without -fno-semantic-interposition.";
  fi;
}

# The functions of a library call each other directly, in one file and from file to file.
case_the_calls_inside_a_library() {
  drop_license;
  add_pin public;
  add_file internal-calls.h src/letters.h;
  add_file internal-calls.c src/letters.c;
  replace src/example.c '#include "../include/example.h"' $'#include "../include/example.h"\n#include "letters.h"';
  replace src/example.c 'strlen(text)' 'example_internal_count_letters(text)';
  expect passes unit-tests;
  expect_direct_calls bin/libexample.so example;
  expect_direct_calls build/deps/unit-tests/lib/libword.so word;
  if ! nm bin/libexample.a | grep -q ' T example_internal_count_letters'; then
    report "a program that takes the static library in finds no internal function in it.";
  fi;
}

# A program sees what a header of include/ declares, and nothing else. A name that only a
# comment has is no declaration.
case_the_names_that_a_program_sees() {
  drop_license;
  start_file src/table.h;
  printf '%s\n' '#ifndef TABLE_H' '#define TABLE_H' '' '/**' ' * The numbers that two files share.' ' */' 'extern const int example_table[2];' '' '#endif // TABLE_H' >> src/table.h;
  start_file src/table.c;
  printf '%s\n' '#include "table.h"' '' '/** {@inheritdoc} */' 'const int example_table[2] = {1, 2};' >> src/table.c;
  name_source src/table.c;
  sed -i '/@brief/a\ *\n * The numbers come from example_table (of src/).' include/example.h;
  expect fails unit-tests 'libexample.so: a program sees example_table, which no header of include/ declares.';
  expect_lines unit-tests 'a program sees' 1;
  sed -i 's/example_table/example_internal_table/' src/table.h src/table.c;
  expect passes unit-tests;
  # A function that only its own file declares is seen too.
  printf '%s\n' '' '/**' ' * Give the first number.' ' *' ' * @return int' ' *   The number.' ' */' 'int example_first(void);' '' \
    '/** {@inheritdoc} */' 'int example_first(void) {' '  return example_internal_table[0];' '}' >> src/table.c;
  expect fails unit-tests 'libexample.so: a program sees example_first, which no header of include/ declares.';
}

# A public header declares two variables, and a program may see both.
case_the_variables_that_a_program_sees() {
  drop_license;
  start_file src/limits.c;
  printf '%s\n' '#include "../include/example.h"' '' '/** {@inheritdoc} */' 'const int example_limits[2] = {1, 2};' '' '/** {@inheritdoc} */' 'const int example_limit = 3;' >> src/limits.c;
  name_source src/limits.c;
  replace include/example.h '#include <stddef.h>' $'#include <stddef.h>\n\n/**\n * The smallest and the largest number.\n */\nextern const int example_limits[2];\n\n/**\n * The largest sum.\n */\nextern const int example_limit;';
  expect passes unit-tests;
}

# What isn't the library's own can still be replaced, as the tests of a library do it.
case_a_program_with_a_malloc_of_its_own() {
  local program="$CASE_PATH/own-malloc";
  expect passes unit-tests;
  if ! gcc -std=c11 -Iinclude -o "$program" "$REPOSITORY_PATH/tests/data/own-malloc.c" -Lbin -lexample; then
    report "the program with a malloc() of its own does not build.";
  elif ! LD_LIBRARY_PATH=bin "$program"; then
    report "the library does not call the malloc() of the program.";
  fi;
}

case_a_library_that_undoes_the_hardening() {
  echo 'LINK="-Wl,-z,lazy"' >> .github/library.conf;
  expect fails unit-tests 'libexample.so has no full RELRO';
  replace .github/library.conf 'LINK="-Wl,-z,lazy"' 'LINK="-Wl,-z,norelro"';
  expect fails unit-tests 'libexample.so has no full RELRO';
}

case_the_install() {
  export PREFIX="$CASE_PATH/prefix";
  expect fails install 'run .github/build.sh first';
  expect passes unit-tests;
  expect passes install;
  expect_file present ../prefix/lib/libexample.so;
  expect_file present ../prefix/lib/libexample.a;
  expect_file present ../prefix/include/example.h;
  expect_file present ../prefix/share/doc/libexample/LICENSE;
  expect_file present ../prefix/share/doc/libexample/NOTICE;

  # The folder for the license can't be made.
  rm -r "$PREFIX/share";
  echo 'This is a file.' > "$PREFIX/share";
  expect fails install 'cannot copy LICENSE into';
}

# A function with a "..." passes each job when it is named and stands in its own header, and the
# compiler finds a caller whose values don't fit the format.
case_a_function_that_breaks_a_rule_on_purpose() {
  local header='include/example_rule_exceptions.h';
  drop_license;
  add_file rule-exceptions.h "$header";
  name_functions example_measure_text;
  add_file rule-exceptions.c src/measure.c;
  replace tests/main.c '#include "../include/example.h"' $'#include "../include/example.h"\n#include "../include/example_rule_exceptions.h"';
  replace tests/main.c '  // What it refuses.' $'  // A function that breaks a rule on purpose.\n  size_t length = example_measure_text("%d and %s", 12, "more");\n  failures += check("a text is measured", length == 11);\n\n  // What it refuses.';
  expect fails unit-tests "$header:20: declare example_measure_text() in another header: RULE_EXCEPTIONS of library.conf doesn't name it.";
  echo 'RULE_EXCEPTIONS="example_measure_text"' >> .github/library.conf;
  expect passes unit-tests;
  expect passes linters;
  expect passes analyzer;
  expect passes sanitizers;
  expect passes 'coverage write';
  expect passes coverage;
  replace tests/main.c '12, "more"' '"12", "more"';
  expect fails unit-tests 'format';
  echo 'RULE_EXCEPTIONS="example-measure-text"' >> .github/library.conf;
  expect_failures "$CHECKS" 'RULE_EXCEPTIONS must hold names of functions';
}

# The list and the header say the same, and nothing else gets through with them.
case_an_exception_that_nobody_named() {
  local header='include/example_rule_exceptions.h';
  local other='declare example_other_text() in another header';
  export EXCEPTIONS_HEADER=$header;
  cp "$REPOSITORY_PATH/tests/data/rule-exceptions.h" "$header";
  cp "$REPOSITORY_PATH/tests/data/rule-exceptions.c" src/measure.c;
  expect_no_report exceptions.sh 'example_measure_text' "$header" include/example.h "$header";
  RULE_EXCEPTIONS='example_measure_text' expect_no_report forms.sh include/example.h "$header" src/measure.c;
  RULE_EXCEPTIONS='example_measure_text' expect_no_report statements.sh "$header" src/measure.c;

  # Without a name, and with a longer one, the "..." is refused in both files.
  printf '%s\n' "$header:15: leave the ... out: gcc does not check what a caller gives there." 'src/measure.c:6: leave the ... out: gcc does not check what a caller gives there.' > "$CASE_PATH/expected.txt";
  RULE_EXCEPTIONS='' expect_report forms.sh "$CASE_PATH/expected.txt" "$header" src/measure.c;
  RULE_EXCEPTIONS='example_measure_text_twice old_example_measure_text' expect_report forms.sh "$CASE_PATH/expected.txt" "$header" src/measure.c;

  # The same function in another header, and in a test.
  sed 's/_RULE_EXCEPTIONS_H/_TEXTS_H/' "$header" > include/example_texts.h;
  cp src/measure.c tests/measure.c;
  printf '%s\n' 'include/example_texts.h:15: leave __attribute__ out: C11 does not have it.' 'include/example_texts.h:15: leave the ... out: gcc does not check what a caller gives there.' \
    'tests/measure.c:6: leave the ... out: gcc does not check what a caller gives there.' > "$CASE_PATH/expected.txt";
  RULE_EXCEPTIONS='example_measure_text' expect_report forms.sh "$CASE_PATH/expected.txt" include/example_texts.h tests/measure.c;
  printf '%s\n' "include/example_texts.h:15: declare example_measure_text() in $header, and only there: it breaks a rule on purpose." > "$CASE_PATH/expected.txt";
  expect_report exceptions.sh "$CASE_PATH/expected.txt" 'example_measure_text' "$header" "$header" include/example_texts.h;
  rm include/example_texts.h tests/measure.c;

  # A function that isn't named, one without a "...", and a name that no header declares.
  replace "$header" '#endif // EXAMPLE' $'void example_plain_text(const char *text);\nsize_t example_other_text(int (*pick)(int value), const char *format, ...);\nstruct example_text { size_t length; };\n\n#endif // EXAMPLE';
  printf '%s\n' "$header:17: declare example_plain_text() in another header, and take it out of RULE_EXCEPTIONS: without a ... it breaks no rule." \
    "$header:18: $other: RULE_EXCEPTIONS of library.conf doesn't name it." "library.conf: RULE_EXCEPTIONS names example_gone, and $header doesn't declare it." > "$CASE_PATH/expected.txt";
  expect_report exceptions.sh "$CASE_PATH/expected.txt" 'example_measure_text example_plain_text example_gone' "$header" include/example.h "$header";
  echo "library.conf: RULE_EXCEPTIONS names example_measure_text, and $header doesn't declare it." > "$CASE_PATH/expected.txt";
  expect_report exceptions.sh "$CASE_PATH/expected.txt" 'example_measure_text' "$header" include/example.h;

  # Another attribute, one more in the same brackets, one of scanf(), and a parameter without a name.
  printf '%s\n' '#ifndef EXAMPLE_RULE_EXCEPTIONS_H' '#define EXAMPLE_RULE_EXCEPTIONS_H' '__attribute__((noreturn)) void example_measure_text(const char *format, ...);' '__attribute__((format(printf, 1, 2), cold)) void example_measure_text(const char *format, ...);' \
    '__attribute__((format(scanf, 1, 2))) void example_measure_text(const char *format, ...);' '__attribute__((format(printf, 1, 2))) void example_measure_text(const char *, ...);' '#endif // EXAMPLE_RULE_EXCEPTIONS_H' > "$header";
  printf '%s\n' "$header:3: leave __attribute__ out: C11 does not have it." "$header:4: leave __attribute__ out: C11 does not have it." \
    "$header:4: write two statements, without the comma between them." "$header:5: leave __attribute__ out: C11 does not have it." > "$CASE_PATH/expected.txt";
  RULE_EXCEPTIONS='example_measure_text' expect_report forms.sh "$CASE_PATH/expected.txt" "$header";
  echo "$header:6: give each parameter a name." > "$CASE_PATH/expected.txt";
  expect_report statements.sh "$CASE_PATH/expected.txt" "$header";
}

# A program names only the library that it calls. The library finds the one that it needs in its own
# folder, wherever that is.
case_an_installed_library_that_needs_another() {
  local program_path="$CASE_PATH/program";
  export PREFIX="$CASE_PATH/prefix";
  drop_license;
  add_pin public;
  use_pin word;
  replace README.md 'It repeats a text and adds two numbers.' $'It repeats a text and adds two numbers.\n\n| [libword](https://example.invalid/libword#installation) | 1.0.0 |';
  expect passes unit-tests;
  expect passes install;
  cp -P build/deps/unit-tests/lib/libword.so build/deps/unit-tests/lib/libword.so.1 "$PREFIX/lib/";
  mv "$PREFIX" "$CASE_PATH/moved";
  printf '%s\n' '#include <example.h>' 'int main(void) {' '  int sum = 0;' '  return example_add(2, 3, &sum) + sum;' '}' > "$program_path.c";
  gcc -std=c11 -I"$CASE_PATH/moved/include" -o "$program_path" "$program_path.c" -L"$CASE_PATH/moved/lib" -Wl,-rpath,"$CASE_PATH/moved/lib" -lexample > "$program_path.txt" 2>&1;
  if [ $? -ne 0 ]; then
    report "a program that names only -lexample doesn't link: $(< "$program_path.txt")";
  fi;
  env -u LD_LIBRARY_PATH "$program_path" > "$program_path.txt" 2>&1;
  if [ $? -ne 5 ]; then
    report "a program that names only -lexample doesn't run: $(< "$program_path.txt")";
  fi;
}

# Function to prepare a release: a gh that only writes down its arguments.
#
# Usage:
#   prepare_release;
prepare_release() {
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' 'echo "$@" > "$CASE_PATH/gh.txt";' > "$CASE_PATH/programs/gh";
  chmod +x "$CASE_PATH/programs/gh";
  export PATH="$CASE_PATH/programs:$PATH";
}

# Function to check what the attach job uploads.
#
# Arguments:
#   $1 - The tag and the files, as gh must get them.
#
# Usage:
#   expect_attached 'v1.2.3 bin/libexample.so.1 bin/libexample.a LICENSE NOTICE';
expect_attached() {
  local expected=$1;
  local attached='';
  expect passes 'attach v1.2.3';
  attached=$(sed "s#$CASE_PATH/library/##g" "$CASE_PATH/gh.txt");
  if [ "$attached" != "release upload $expected --clobber" ]; then
    report "gh got: $attached";
  fi;
}

case_the_release_files() {
  expect fails 'attach v1.2.3' 'run .github/build.sh first';
  expect passes unit-tests;
  expect fails attach "attach needs the release's tag";
  prepare_release;
  expect_attached 'v1.2.3 bin/libexample.so.1 bin/libexample.a LICENSE NOTICE';
}

# A file that the README doesn't name isn't attached: its steps install another one.
case_a_release_that_the_readme_does_not_install() {
  expect passes unit-tests;
  prepare_release;
  sed -i 's/libexample\.so\.1/libexample.so.2/' README.md;
  expect fails linters 'write libexample.so.1, and not libexample.so.2: CITATION.cff has the main version 1, and the build makes this file.';
  expect fails 'attach v1.2.3' "the places above don't name the files of the next release.";
  sed -i '/^## Installation/,/^## Contributing/d' README.md;
  expect passes linters;
  expect fails 'attach v1.2.3' 'README.md: name libexample.so.1: a release gets this file, and without its name nobody installs it.';
  expect_lines attach 'README.md: name libexample.a: ' 1;
  expect_file absent ../gh.txt;
}

# The version of a release. With another one in CITATION.cff, nothing is attached.
case_a_release_with_another_version() {
  expect passes unit-tests;
  prepare_release;
  expect fails 'attach v1.2.4' 'CITATION.cff: write the line "version: 1.2.4", as this release has it, and not 1.2.3.';
  expect_file absent ../gh.txt;
  # The copyright of a library that is older has two years.
  sed -i 's/Copyright 2026 /Copyright 2024-2026 /' NOTICE;
  sed -i 's/Copyright 2026 \(.*\)     |$/Copyright 2024-2026 \1|/' src/*.c include/*.h tests/*.[ch] .github/build.sh .github/workflows/*.yml;
  # Nobody wrote what a build made.
  touch bin/made.sh;
  expect_attached 'v1.2.3 bin/libexample.so.1 bin/libexample.a LICENSE NOTICE';
}

# A library that somebody keeps under another license. It has no NOTICE, and nothing is asked of it
# but the version, which belongs to the name of its shared file.
case_a_library_with_another_license() {
  local problem='the shared library has no version, so its file is libexample.so, and not libexample.so.<main version>.';
  export PREFIX="$CASE_PATH/prefix";
  echo 'You may do what you want.' > LICENSE;
  rm NOTICE CITATION.cff;
  sed -i '/SPDX-License-Identifier/d' src/*.c include/*.h tests/*.[ch] .github/build.sh .github/workflows/*.yml;
  expect passes unit-tests;
  expect passes install;
  expect_file present ../prefix/share/doc/libexample/LICENSE;
  expect_file absent ../prefix/share/doc/libexample/NOTICE;
  expect fails linters "$problem";
  prepare_release;
  expect fails 'attach v1.2.3' "$problem";
  expect_file absent ../gh.txt;
  # Two numbers are no version, and the scripts can't read it.
  echo 'version: 1.2' > CITATION.cff;
  expect fails linters "$problem";
  echo 'version: 1.2.3' > CITATION.cff;
  expect passes linters;
  expect passes unit-tests;
  expect_attached 'v1.2.3 bin/libexample.so.1 bin/libexample.a LICENSE';
}

# Each file that a library under Apache-2.0 needs. Without LICENSE and NOTICE, there is no
# license to look for.
case_a_library_that_lost_its_license() {
  local file='';
  local message='';
  for message in 'LICENSE: take the text of ' 'NOTICE: write the file: ' 'CITATION.cff: write the file: '; do
    file=${message%%:*};
    mv "$file" "$CASE_PATH/";
    expect fails unit-tests "$message";
    mv "$CASE_PATH/$file" .;
  done;
  sed -i '/^## License/,$d' README.md;
  expect fails unit-tests 'write the section "## License"';
  rm LICENSE NOTICE;
  expect passes unit-tests;
}

# Each kind of file: six C files, two scripts and three workflows. The files of a build don't count.
case_a_file_without_its_author() {
  cp .github/workflows/release.yml .github/workflows/other.yaml;
  printf '%s\n' '#!/bin/bash' '#' '# Prints a word.' '' 'echo word;' > tests/word.sh;
  expect fails unit-tests 'tests/word.sh: start the file with the box of the license';
  expect_lines unit-tests 'start the file with the box' 1;
  sed -i '/SPDX-License-Identifier/d' src/*.c include/*.h tests/*.[ch] .github/build.sh .github/workflows/*.y*ml;
  mkdir -p build;
  touch build/made.c;
  expect fails unit-tests;
  expect_lines unit-tests 'start the file with the box' 11;
}

# Function to check a shared library in a folder: the file with the main version, the name
# inside it, and the link without the version beside it.
#
# Arguments:
#   $1 - The folder.
#   $2 - The library's name.
#   $3 - The main version; empty for a library that has none, and so no link.
#
# Usage:
#   expect_shared_library "$PREFIX/lib" libexample 1;
expect_shared_library() {
  local folder=$1;
  local name=$2;
  local file="$2.so${3:+.$3}";
  if [[ ! -f "$folder/$file" || -L "$folder/$file" ]]; then
    report "$folder has no file $file.";
    return;
  fi;
  if ! readelf -d "$folder/$file" | grep -qF "soname: [$file]"; then
    report "$folder/$file does not hold its name.";
  fi;
  if [[ "$file" != "$name.so" && "$(readlink "$folder/$name.so")" != "$file" ]]; then
    report "$folder/$name.so is no link to $file.";
  fi;
}

# Function to check which file a shared library or a program asks for when it starts.
#
# Arguments:
#   $1 - The library or the program.
#   $2 - The file that it has to ask for.
#
# Usage:
#   expect_loaded bin/libexample.so.1 libword.so.1;
expect_loaded() {
  if ! readelf -d "$1" | grep -qF "(NEEDED)             Shared library: [$2]"; then
    report "$1 does not ask for $2.";
  fi;
}

# Function to start the program of a case with the shared libraries of one folder.
#
# Arguments:
#   $1 - The folder.
#   $2 - How it has to end: 5 is the sum, and 127 is what the system gives when a file is missing.
#   $3 - A text that it has to print; may be empty.
#
# Usage:
#   expect_start "$PREFIX/lib" 127 'libexample.so.1: cannot open shared object file';
expect_start() {
  local folder=$1;
  local wanted_status=$2;
  local text=$3;
  LD_LIBRARY_PATH="$folder" "$CASE_PATH/program" > "$CASE_PATH/program.txt" 2>&1;
  if [[ $? -ne "$wanted_status" || "$(< "$CASE_PATH/program.txt")" != *"$text"* ]]; then
    report "the program with $folder doesn't end with $wanted_status and \"$text\": $(< "$CASE_PATH/program.txt")";
  fi;
}

# A shared library has its main version in its name and inside. A program that was built with one
# main version doesn't start with another one alone, and both can stand in one folder.
case_the_main_version_of_a_shared_library() {
  local first="$CASE_PATH/first";
  local second="$CASE_PATH/second";
  local third="$CASE_PATH/third";
  export PREFIX="$first";
  expect passes unit-tests;
  expect passes install;
  expect_shared_library "$first/lib" libexample 1;
  printf '%s\n' '#include <example.h>' 'int main(void) {' '  int sum = 0;' '  return example_add(2, 3, &sum) + sum;' '}' > "$CASE_PATH/program.c";
  if ! gcc -std=c11 -I"$first/include" -o "$CASE_PATH/program" "$CASE_PATH/program.c" -L"$first/lib" -lexample > "$CASE_PATH/program.txt" 2>&1; then
    report "the program doesn't link: $(< "$CASE_PATH/program.txt")";
  fi;
  expect_loaded "$CASE_PATH/program" libexample.so.1;
  expect_start "$first/lib" 5 '';

  # The next main version. What is built has the one before, and nothing of it stays in bin/.
  sed -i 's/^version: .*/version: 12.0.0/' CITATION.cff;
  expect fails install 'there is no bin/libexample.so.12: run .github/build.sh first.';
  expect passes unit-tests;
  expect_shared_library bin libexample 12;
  expect_file absent bin/libexample.so.1;
  export PREFIX="$second";
  expect passes install;
  expect_shared_library "$second/lib" libexample 12;
  # The program doesn't start with it alone, and the system names the file that is missing.
  expect_start "$second/lib" 127 'libexample.so.1: cannot open shared object file';

  # Both side by side. The link leads to the one that came last, and the program finds its own.
  export PREFIX="$first";
  expect passes install;
  expect_shared_library "$first/lib" libexample 12;
  if [ ! -f "$first/lib/libexample.so.1" ]; then
    report "$first/lib has lost libexample.so.1.";
  fi;
  expect_start "$first/lib" 5 '';

  # A file without the number, as an earlier version of these scripts installed it, becomes the link.
  export PREFIX="$third";
  mkdir -p "$third/lib";
  echo 'An old library.' > "$third/lib/libexample.so";
  expect passes install;
  expect_shared_library "$third/lib" libexample 12;
  rm bin/libexample.so.12;
  expect fails install 'there is no bin/libexample.so.12: run .github/build.sh first.';

  # Without a version that the scripts can read, the name has no number, and nothing links to it.
  echo 'You may do what you want.' > LICENSE;
  rm NOTICE CITATION.cff;
  sed -i '/SPDX-License-Identifier/d' src/*.c include/*.h tests/*.[ch] .github/build.sh .github/workflows/*.yml;
  export PREFIX="$CASE_PATH/fourth";
  expect passes unit-tests;
  expect passes install;
  expect_shared_library bin libexample '';
  expect_shared_library "$CASE_PATH/fourth/lib" libexample '';
}

# A pin has the main version of its tag in the name of its shared library, and the library asks
# for that file. On the branch next, the version stands in the pin's CITATION.cff.
case_the_main_version_of_a_pin() {
  local pins=build/deps/unit-tests;
  local pin_path="$CASE_PATH/pins/libword.git";
  drop_license;
  add_pin public;
  use_pin word;
  replace README.md 'It repeats a text and adds two numbers.' $'It repeats a text and adds two numbers.\n\n| [libword](https://example.invalid/libword#installation) | 1.0.0 |';
  expect passes unit-tests;
  expect_shared_library "$pins/lib" libword 1;
  expect_loaded bin/libexample.so.1 libword.so.1;

  # Pins that an earlier version of these scripts built have no number in their names. They are
  # built again.
  sed -i 's/ lib<name>\.so\.<main version>$//' "$pins/state.txt";
  rm "$pins/lib/libword.so.1";
  expect passes unit-tests;
  expect_shared_library "$pins/lib" libword 1;

  # Another main version of the pin.
  pin_libword v13.2.1;
  sed -i 's/libword#installation) | 1.0.0 |/libword#installation) | 13.2.1 |/' README.md;
  expect passes unit-tests;
  expect_shared_library "$pins/lib" libword 13;
  expect_file absent "$pins/lib/libword.so.1";
  expect_loaded bin/libexample.so.1 libword.so.13;

  # The branch next without a version, and with one.
  git -C "$pin_path" checkout --quiet -B next;
  sed -i 's/^libword v13.2.1/libword next/' .github/deps.txt;
  expect passes unit-tests;
  expect_shared_library "$pins/lib" libword '';
  expect_loaded bin/libexample.so.1 libword.so;
  printf '%s\n' 'cff-version: 1.2.0' 'title: libword' 'version: 4.0.0' 'license: Apache-2.0' > "$pin_path/CITATION.cff";
  git -C "$pin_path" add CITATION.cff;
  git -C "$pin_path" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Name the next release';
  git -C "$pin_path" checkout --quiet --detach v1.0.0;
  expect passes unit-tests;
  expect_shared_library "$pins/lib" libword 4;
  expect_loaded bin/libexample.so.1 libword.so.4;
}

# The README of a library under Apache-2.0 downloads the shared library with its main version, and
# makes the link that the build of a program takes.
case_the_download_of_a_shared_library() {
  local fence='```';
  local address='https://example.invalid/libexample/releases/download/$VERSION';
  local link='sudo ln -sf libexample.so.3 /usr/local/lib/libexample.so';
  local wanted="the release has the file libexample.so.3: download that one, under that name, and make the link for the build of a program: \"$link\".";
  local download='';
  sed -i 's/^version: .*/version: 3.1.0/' CITATION.cff;
  printf '%s\n' '' '## Installation' '' '1. Download the library:' '' "   ${fence}bash" '   VERSION=v3.1.0' \
    "   sudo curl -fL $address/libexample.so.3 -o /usr/local/lib/libexample.so.3" "   $link" \
    "   sudo curl -fL $address/libexample.a -o /usr/local/lib/libexample.a" "   $fence" >> README.md;
  expect passes unit-tests;
  # The file without its number, with another number, and under another name.
  for download in "$address/libexample.so -o /usr/local/lib/libexample.so" "$address/libexample.so.2 -o /usr/local/lib/libexample.so.2" \
    "$address/libexample.so.31 -o /usr/local/lib/libexample.so.31" "$address/libexample.so.3 -o /usr/local/lib/libexample.so" "$address/libexample.so"; do
    sed -i "s|^   sudo curl -fL .*libexample\\.so.*|   sudo curl -fL $download|" README.md;
    expect fails unit-tests "README.md:80: $wanted";
  done;
  sed -i "s|^   sudo curl -fL .*libexample\\.so.*|   sudo curl -fL $address/libexample.so.3 -o /usr/local/lib/libexample.so.3|" README.md;
  expect passes unit-tests;
  # The link: none, one to another number, and one under the name of another library or of
  # another version.
  sed -i "s|^   $link\$|   sudo ldconfig|" README.md;
  expect fails unit-tests "README.md:80: make the link for the build of a program behind the download: \"$link\".";
  for download in 'libexample.so.31 /usr/local/lib/libexample.so' 'libexample.so.3 /usr/local/lib/libother.so' 'libexample.so.3 /usr/local/lib/libexample.so.4' \
    'libexample.so.3 /usr/local/lib/libexample_so' 'libexample.so.3 /usr/local/lib/otherlibexample.so' 'libexampleXso.3 /usr/local/lib/libexample.so'; do
    sed -i "s|^   sudo l[dn].*|   sudo ln -sf $download|" README.md;
    expect fails unit-tests "README.md:80: make the link for the build of a program behind the download: \"$link\".";
  done;
  # The link may stand in another folder, or where the steps are.
  for download in 'libexample.so.3 /opt/lib/libexample.so' 'libexample.so.3 libexample.so'; do
    sed -i "s|^   sudo ln -sf .*|   sudo ln -sf $download|" README.md;
    expect passes unit-tests;
  done;
  # A library for tests is a file of its own, and a README without a version is left alone.
  sed -i "s|^   sudo ln -sf libexample.so.3 libexample.so\$|   $link\n   sudo curl -fL $address/libexample_test.so -o /usr/local/lib/libexample_test.so|" README.md;
  expect fails unit-tests 'README.md:82: the release has the file libexample_test.so.3: download that one';
  expect_lines unit-tests 'the release has the file' 1;
  sed -i '/^   VERSION=v3.1.0$/d' README.md;
  expect passes unit-tests;
}

# The README names the version that it installs, and CITATION.cff names the same one. So the pull
# request that forgets one of them fails, and not the release after it.
case_a_citation_behind_the_readme() {
  local fence='```';
  printf '%s\n' '' '## Installation' '' '1. Download the library:' '' "   ${fence}bash" '   VERSION=v1.3.0' "   $fence" >> README.md;
  sed -i 's/^version: .*/version: 1.2.9/' CITATION.cff;
  expect fails unit-tests 'CITATION.cff: write the line "version: 1.3.0", as the README installs it, and not 1.2.9.';
  sed -i 's/^version: .*/version: 1.3.0/' CITATION.cff;
  expect passes unit-tests;

  # The last line of the README is read too when nothing ends it.
  printf '%s' 'VERSION=v1.4.0' >> README.md;
  expect fails unit-tests 'CITATION.cff: write the line "version: 1.4.0", as the README installs it, and not 1.3.0.';
}

# The box of the license holds the author's name with its accents, and it is no doc comment. It
# may stand in the first lines of a file only, and nothing else has an accent.
case_the_box_of_a_file() {
  local fence='```';
  printf '/**\n * @file planted.c\n * @brief Hold a number of Adri\xC3\xA1n.\n */\n' > src/planted.c;
  add_box src/planted.c;
  # The first line under the box is checked again.
  sed -i '15s/$/ /' src/planted.c;
  printf '%s\n' 'src/planted.c:15: remove the spaces at the end of the line.' 'src/planted.c:18: write only ASCII: the line holds the byte 0xC3.' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/planted.c;
  sed -i '1,15d; s/ of Adri.*/./' src/planted.c;
  expect_no_report style.sh src/planted.c;
  echo >> src/planted.c;
  sed '/^\*\/$/q' include/example.h >> src/planted.c;
  printf '%s\n' 'src/planted.c:6: write // for a step or a note, and /** ... */ for the rest; never /* ... */.' \
    'src/planted.c:8: write only ASCII: the line holds the byte 0xC3.' 'src/planted.c:17: write only ASCII: the line holds the byte 0xC3.' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/planted.c;

  # A comment that is only like a box is a comment like any other.
  printf '/**\n  +---+\n  | Adri\xC3\xA1n |\n*/\n' > src/planted.c;
  printf '%s\n' 'src/planted.c:3: write only ASCII: the line holds the byte 0xC3.' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" src/planted.c;
  printf '%s\n' 'src/planted.c:1: write // for a step or a note, and /** ... */ for the rest; never /* ... */.' > "$CASE_PATH/expected.txt";
  printf '%s\n' '/*' '  +---+' '  A number.' '*/' > src/planted.c;
  expect_report style.sh "$CASE_PATH/expected.txt" src/planted.c;
  printf '%s\n' '/*' '  | A number |' '*/' > src/planted.c;
  expect_report style.sh "$CASE_PATH/expected.txt" src/planted.c;
  # The box of one example hides nothing in the next one.
  printf '%s\n' "${fence}c" > words.md;
  sed '/^\*\/$/q' include/example.h >> words.md;
  printf '%s\n' '' 'int number = 1;' "$fence" '' "${fence}c" '/*' '  | A number |' '*/' "$fence" >> words.md;
  printf '%s\n' 'words.md:21: write // for a step or a note, and /** ... */ for the rest; never /* ... */.' > "$CASE_PATH/expected.txt";
  expect_report style.sh "$CASE_PATH/expected.txt" words.md;
}

# Where a box differs, the message names the line. A name with an accent has a line as long as
# the others.
case_a_box_with_a_mistake() {
  local files=(src/example.c include/example.h tests/main.c .github/build.sh .github/workflows/release.yml);
  expect_no_report license.sh libexample README.md "${files[@]}";
  sed -i '3s/ |$/|/' src/example.c;
  sed -i '12s/ |$/  |/' include/example.h;
  sed -i '1i // A program.' tests/main.c;
  sed -i '2d' .github/build.sh;
  sed -i '13d' .github/workflows/release.yml;
  sed -n 3p tests/greeting_main.c > "$CASE_PATH/row.txt";
  printf '%s\n' "src/example.c:3: write this line of the box as \"$(< "$CASE_PATH/row.txt")\"." \
    "include/example.h:12: write this line of the box as \"$(sed -n 12p tests/greeting_main.c)\"." \
    'tests/main.c:11: move this box to the start of the file.' \
    '.github/build.sh:2: write this line of the box as "#".' \
    '.github/workflows/release.yml:13: leave one empty line under the box.' > "$CASE_PATH/expected.txt";
  expect_report license.sh "$CASE_PATH/expected.txt" libexample README.md "${files[@]}";
}

# This repository follows its own rules, and its example is released with it.
case_the_license_of_this_repository() {
  local line='';
  cd "$REPOSITORY_PATH" || exit 1;
  expect_no_report license.sh c-library-ci README.md scripts/*.sh scripts/*.c tests/*.sh .github/build.sh .github/workflows/*.yml;
  line=$(grep '^version: ' CITATION.cff);
  if ! grep -qxF "$line" example/CITATION.cff; then
    report "example/CITATION.cff has another version than CITATION.cff, which has the $line.";
  fi;
  line=$(sed -n 2p NOTICE);
  if ! grep -qxF "$line" example/NOTICE; then
    report "example/NOTICE has another copyright than NOTICE: $line.";
  fi;
}

# Function to make a folder a git repository with one commit, which has all of
# the folder's files.
#
# Arguments:
#   $1 - The folder.
#
# Usage:
#   commit_folder "$CASE_PATH/shared";
commit_folder() {
  local folder=$1;
  git -C "$folder" init --quiet;
  git -C "$folder" add .;
  git -C "$folder" -c user.name=test -c user.email=test@example.invalid commit --quiet -m 'Add the files';
}

case_the_scripts_from_their_repository() {
  local commit='';
  local shared_path="$CASE_PATH/shared";
  mkdir "$shared_path";
  cp -r "$REPOSITORY_PATH/scripts" "$shared_path/";
  commit_folder "$shared_path";
  commit=$(git -C "$shared_path" rev-parse HEAD);
  unset C_LIBRARY_CI_PATH;
  sed -i "s#^REPOSITORY=.*#REPOSITORY='file://$shared_path';#" .github/build.sh;

  # A commit the repository doesn't have, then the one it has.
  write_down_pauses;
  expect fails unit-tests 'cannot fetch c-library-ci at 0000000';
  expect_pauses '5 20 60';
  expect_tries 4 '^fatal: remote error: ';
  sed -i "s/0000000000000000000000000000000000000000/$commit/" .github/build.sh .github/workflows/*.yml;
  expect passes unit-tests;

  # The first try worked, so no pause is added to those of the commit before.
  expect_pauses '5 20 60';

  # They are fetched once.
  rm -rf "$shared_path";
  expect passes unit-tests;
}

# Function to make the library a repository of its own, beside one that has the
# shared scripts, and to let build.sh fetch them from there.
#
# Usage:
#   fetch_into_a_repository;
fetch_into_a_repository() {
  local shared_path="$CASE_PATH/shared";
  local commit='';
  mkdir "$shared_path";
  cp -r "$REPOSITORY_PATH/scripts" "$shared_path/";
  commit_folder "$shared_path";
  commit=$(git -C "$shared_path" rev-parse HEAD);
  sed -i "s#^REPOSITORY=.*#REPOSITORY='file://$shared_path';#; s/0000000000000000000000000000000000000000/$commit/" .github/build.sh;
  commit_folder "$PWD";
  unset C_LIBRARY_CI_PATH;
}

# Function to expect that build.sh stops before it fetches anything, and leaves
# the library's own repository at its commit.
#
# Usage:
#   expect_the_repository_untouched;
expect_the_repository_untouched() {
  local head_before='';
  local head_after='';
  head_before=$(git rev-parse HEAD);
  expect fails unit-tests "Error: cannot create a repository in $PWD/build/c-library-ci.";
  head_after=$(git rev-parse HEAD);
  if [ "$head_before" != "$head_after" ]; then
    report "the library's own repository was at $head_before, and is at $head_after";
  fi;
}

case_no_folder_for_the_scripts() {
  fetch_into_a_repository;
  rm -rf build;
  echo 'This is a file.' > build;
  expect_the_repository_untouched;
}

case_no_repository_for_the_scripts() {
  local git_program='';
  git_program=$(command -v git);
  fetch_into_a_repository;
  mkdir "$CASE_PATH/programs";
  printf '%s\n' '#!/bin/bash' '[ "$1" = init ] && exit 1;' "exec '$git_program' \"\$@\";" > "$CASE_PATH/programs/git";
  chmod +x "$CASE_PATH/programs/git";
  export PATH="$CASE_PATH/programs:$PATH";
  expect_the_repository_untouched;
}

# Function to print each place in a folder where a script is written in another
# language than bash: a file of a kind that the repository doesn't have, another
# first line, and a call of another language's program.
#
# Arguments:
#   $1 - The folder.
#
# Usage:
#   find_other_languages "$REPOSITORY_PATH";
find_other_languages() {
  local folder=$1;
  local file='';
  local name='';
  local first_line='';
  while IFS= read -r file; do
    name=${file##*/};
    if [[ ! "$name" =~ $KNOWN_FILE_PATTERN ]]; then
      echo "$file is of a kind that isn't known here.";
    fi;
    IFS= read -r first_line < "$folder/$file";
    if [[ "$first_line" == '#!'* && "$first_line" != '#!/bin/bash' ]]; then
      echo "$file starts with $first_line.";
    fi;
    if [[ "$name" == *.sh || "$name" == *.yml ]]; then
      grep -HnE "$OTHER_LANGUAGE_PATTERN" "$folder/$file";
    fi;
  done < <(cd "$folder" && find . \( -name .git -o -path ./build -o -path ./bin -o -path ./example/build -o -path ./example/bin \) -prune -o -type f -print | sort);
}

# Every script of this repository is bash. First, that each other one is found.
case_a_script_in_another_language() {
  local found_lines='';
  local program='';
  mkdir "$CASE_PATH/scripts";
  cd "$CASE_PATH/scripts" || exit 1;
  echo 'print("count")' > count.py;
  printf '%s\n' '#!/usr/bin/env perl' 'print "count";' > count.sh;
  printf '%s\n' '#!/bin/bash' 'echo "a python"; # No call, and neither is awkward or my_awk.' > right.sh;
  program='awk';
  printf '%s\n' '#!/bin/bash' "ls | $program '{ print }';" > pipe.sh;
  program='python3';
  printf '%s\n' 'run: |' "  if ! $program -c 'print(1)'; then" > step.yml;
  found_lines=$(find_other_languages "$PWD");
  if [ "$(grep -c '' <<< "$found_lines")" -ne 4 ]; then
    report "4 of the 5 files are in another language. These were found: $found_lines";
  fi;
  found_lines=$(find_other_languages "$REPOSITORY_PATH");
  if [ -n "$found_lines" ]; then
    report "write each script in bash: $found_lines";
  fi;
}

# Function to run one case in its own folder, and to print how it ended.
#
# Arguments:
#   $1 - The case's name.
#
# Usage:
#   run_case a_leak;
run_case() {
  local case_name=$1;
  export CASE_PATH="$WORK_PATH/$case_name";
  mkdir "$CASE_PATH" && cp -r "$REPOSITORY_PATH/example" "$CASE_PATH/library" && cd "$CASE_PATH/library" || exit 1;

  # Each case builds version 1, whatever version this repository has.
  set_version 1.2.3;
  rm -rf bin build;
  "case_$case_name";
  if [ -f "$CASE_PATH/problems.txt" ]; then
    echo "FAIL: $case_name";
    sed 's/^/    /' "$CASE_PATH/problems.txt";
    exit 1;
  fi;
  echo "PASS: $case_name";
}

# Function to run one case for CASE_SECONDS at most. timeout can't call a function, so this
# script starts itself again.
#
# Arguments:
#   $1 - The case's name.
#
# Usage:
#   run_case_in_time a_leak;
run_case_in_time() {
  local case_name=$1;
  local exit_code=0;
  local log_file='';
  local place='';
  CASES_PATH="$WORK_PATH" timeout -k 10 "$CASE_SECONDS" "$script_path" "$case_name";
  exit_code=$?;

  # A case ends with 0 or 1, and timeout with 124, or with 137 after its second signal.
  if [ "$exit_code" -ge 124 ]; then
    log_file=$(find "$WORK_PATH/$case_name" -maxdepth 1 -name '*.log' -printf '%T@ %p\n' | sort -n | tail -n 1);
    if [ -n "$log_file" ]; then
      place=" The last line of ${log_file##*/}: $(tail -n 1 "${log_file#* }")";
    fi;
    echo "FAIL: $case_name";
    echo "    It still ran after $CASE_SECONDS seconds, and was stopped.$place";
  fi;
  return "$exit_code";
}

# The one case that run_case_in_time() asks for.
if [ "$IS_ONE_CASE" = 'yes' ]; then
  run_case "$1";
  exit 0;
fi;

# Choose the cases: the ones named, or all.
cases=("$@");
for case_name in "${cases[@]}"; do
  if ! declare -F "case_$case_name" > /dev/null; then
    echo "Error: there is no case with the name $case_name." >&2;
    exit 1;
  fi;
done;
if [ "${#cases[@]}" -eq 0 ]; then
  mapfile -t cases < <(compgen -A function case_ | sed 's/^case_//');
fi;

# Run them, a core each, and count the ones that fail.
failed_cases=0;
running_cases=0;
core_count=$(nproc);
for case_name in "${cases[@]}"; do
  if [ "$running_cases" -ge "$core_count" ]; then
    wait -n || failed_cases=$((failed_cases + 1));
    running_cases=$((running_cases - 1));
  fi;
  run_case_in_time "$case_name" &
  running_cases=$((running_cases + 1));
done;
while [ "$running_cases" -gt 0 ]; do
  wait -n || failed_cases=$((failed_cases + 1));
  running_cases=$((running_cases - 1));
done;

echo "${#cases[@]} cases, $failed_cases failed.";
if [ "$failed_cases" -ne 0 ]; then
  exit 1;
fi;
