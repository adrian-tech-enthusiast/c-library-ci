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

# @file example_output.sh
# @brief Runs an example of the README, and compares what it prints with what the README shows.
#
# The README shows it behind the example, before the next heading and the next C block:
# - in a sentence on the first line: It prints `hello`.
# - in a block, whose language is mostly `text`: the first one that isn't `bash`
# - in a block with the language `console`, which has commands and what each one prints
#
# An example that needs more has an entry in SPECIAL_EXAMPLES of library.conf: a file that the
# reader has to bring, or a reason why the two differ.
#
# helper.sh loads this file, and has fail(), clean_folder() and the settings.
#
# @usage
#   source example_output.sh;

# What stands behind an example in the README.
HEADING_PATTERN='^#{1,6} ';
FENCE_PATTERN='^([[:blank:]]*)```([[:alnum:]]*)[[:blank:]]*$';
SENTENCE_PATTERN='^[[:blank:]]*It prints `([^`]+)`';
# A command of a console block, which the check starts without a shell.
COMMAND_PATTERN='^\$ [^[:space:]]+';
SHELL_LETTERS_PATTERN='[]"'\''\<>|&;$`*?(){}[]';
# An entry of SPECIAL_EXAMPLES: the number, what is special, and the reason.
SPECIAL_EXAMPLE_PATTERN='^([1-9][0-9]*) (reads ([[:alnum:]_][[:alnum:]_.-]*)|differs): ([^;]+)$';
EXAMPLE_FILE_SIZE=10240;   # How many KB an example may print, or write into a file.

declare -A EXAMPLE_FILES=();         # The file that an example reads, by the example's number.
declare -A DIFFERENCE_REASONS=();    # Why an example prints something else, by its number.
SHOWN_LANGUAGES=();   # The languages of the blocks behind an example.
SHOWN_TEXTS=();       # What these blocks hold.
SHOWN_OUTPUT='';      # What the README shows of the example's output.
SHOWN_KIND='';        # "text", "console", or "nothing" when the README shows none.
COMPARED_COUNT=0;     # How many examples print what the README shows.

# Function to read SPECIAL_EXAMPLES into EXAMPLE_FILES and DIFFERENCE_REASONS.
#
# Usage:
#   read_special_examples;
read_special_examples() {
  local rest=$SPECIAL_EXAMPLES;
  local entry='';
  local number='';
  local reason='';
  while [ -n "$rest" ]; do
    entry=${rest%%; *};
    if [ "$entry" = "$rest" ]; then
      rest='';
    else
      rest=${rest#*; };
    fi;
    if [[ ! "$entry" =~ $SPECIAL_EXAMPLE_PATTERN ]]; then
      fail "library.conf: SPECIAL_EXAMPLES can't have the entry \"$entry\". Write \"1 reads cities.csv: the reason\" or \"2 differs: the reason\", and \"; \" between two of them.";
    fi;
    number=${BASH_REMATCH[1]};
    reason=${BASH_REMATCH[4]};
    if [ "${#reason}" -lt "$MIN_REASON_LENGTH" ]; then
      fail "library.conf: SPECIAL_EXAMPLES must hold the reason why example $number is special.";
    fi;
    if [ -n "${EXAMPLE_FILES[$number]:-}${DIFFERENCE_REASONS[$number]:-}" ]; then
      fail "library.conf: SPECIAL_EXAMPLES names example $number twice.";
    fi;
    if [ -n "${BASH_REMATCH[3]}" ]; then
      EXAMPLE_FILES[$number]=${BASH_REMATCH[3]};
    else
      DIFFERENCE_REASONS[$number]=$reason;
    fi;
  done;
}

# Function to read what stands behind an example, up to the next heading or the next C block:
# it fills SHOWN_LANGUAGES and SHOWN_TEXTS, and SHOWN_OUTPUT with the output of a sentence.
#
# Arguments:
#   $1 - The README.
#   $2 - The example's first line there, from 1.
#
# Usage:
#   read_blocks_behind "$PROJECT_PATH/README.md" 82;
read_blocks_behind() {
  local readme_file=$1;
  local first_line=$2;
  local readme_lines=();
  local line='';
  local indent='';
  local language='c';   # The one of the block that is open: first, the example's own.
  local text='';
  local is_first_line=1;
  SHOWN_LANGUAGES=();
  SHOWN_TEXTS=();
  SHOWN_OUTPUT='';
  mapfile -t readme_lines < "$readme_file";
  for line in "${readme_lines[@]:first_line - 1}"; do
    # Inside a block: take its lines, without the indent that it has in a list.
    if [ -n "$language" ]; then
      if [[ ! "$line" =~ $FENCE_END_PATTERN ]]; then
        text+="${line#"$indent"}"$'\n';
        continue;
      fi;
      if [ "$language" != 'c' ] && [ "$language" != 'bash' ]; then
        SHOWN_LANGUAGES+=("$language");
        SHOWN_TEXTS+=("$text");
      fi;
      language='';
      continue;
    fi;

    # Between two blocks: only the first line can be the sentence with the output.
    if [[ "$line" =~ $HEADING_PATTERN || "$line" =~ $CODE_FENCE_PATTERN ]]; then
      return 0;
    fi;
    if [[ "$line" =~ $FENCE_PATTERN ]]; then
      indent=${BASH_REMATCH[1]};
      language=${BASH_REMATCH[2]:-text};
      text='';
      is_first_line=0;
    elif [[ "$line" =~ [^[:blank:]] ]]; then
      if [[ "$is_first_line" -eq 1 && "$line" =~ $SENTENCE_PATTERN ]]; then
        SHOWN_OUTPUT=${BASH_REMATCH[1]};
      fi;
      is_first_line=0;
    fi;
  done;
}

# Function to find what the README shows of an example's output: it sets SHOWN_KIND and
# SHOWN_OUTPUT. When the example reads a file, the first block behind it is this file.
#
# Arguments:
#   $1 - The example's name, for the messages.
#   $2 - Its number in the README, from 1.
#
# Usage:
#   find_shown_output 'example 1' 1;
find_shown_output() {
  local name=$1;
  local example_number=$2;
  local file=${EXAMPLE_FILES[$example_number]:-};
  local block=0;
  SHOWN_KIND='text';
  if [ -n "$file" ]; then
    if [ "${#SHOWN_TEXTS[@]}" -eq 0 ]; then
      fail "$name reads $file, says SPECIAL_EXAMPLES of library.conf, but no block behind the example shows this file.";
    fi;
    block=1;
  fi;
  if [ -n "$SHOWN_OUTPUT" ]; then
    return 0;
  fi;
  if [ "${#SHOWN_TEXTS[@]}" -le "$block" ]; then
    SHOWN_KIND='nothing';
    return 0;
  fi;
  SHOWN_OUTPUT=${SHOWN_TEXTS[block]};
  if [ "${SHOWN_LANGUAGES[block]}" = 'console' ]; then
    SHOWN_KIND='console';
  fi;
}

# Function to print the end of what an example printed: its last lines, but not all of an endless
# line.
#
# Arguments:
#   $1 - The file with what it printed.
#
# Usage:
#   print_output_end "$build_path/example_1.txt";
print_output_end() {
  tail -n 20 "$1" | tail -c 4000;
  echo '';
}

# Function to run an example once, and to add what it prints to a file. It returns the
# example's exit code. The two streams come in the order that a terminal shows, because stdbuf
# lets the program write each line at once. An example that waits for ever, or prints for ever,
# must not hold the job.
#
# Arguments:
#   $1 - The example's name, for the messages.
#   $2 - Its folder. The program stands beside it, with .app at the end.
#   $3 - The file for its standard input.
#   $4 - The file that takes what it prints.
#   $5... - The program's arguments.
#
# Usage:
#   start_example 'example 1' "$build_path/example_1" /dev/null "$build_path/example_1.txt";
start_example() {
  local name=$1;
  local run_path=$2;
  local input_file=$3;
  local output_file=$4;
  local exit_code=0;
  shift 4;
  (
    # A lower limit that is there already stays.
    ulimit -f "$EXAMPLE_FILE_SIZE" 2> /dev/null;
    LD_LIBRARY_PATH="$PROJECT_PATH/bin:$PINS_PATH/lib" timeout "$EXAMPLE_SECONDS" stdbuf -oL "$run_path.app" "$@" < "$input_file" >> "$output_file" 2>&1;
  );
  exit_code=$?;

  # timeout ends with 124; a program that a signal stops, with 128 or more.
  if [ "$exit_code" -eq 124 ]; then
    print_output_end "$output_file";
    fail "$name still ran after $EXAMPLE_SECONDS seconds.";
  fi;
  if [ "$exit_code" -ge 128 ]; then
    print_output_end "$output_file";
    fail "$name crashed: exit code $exit_code.";
  fi;
  return "$exit_code";
}

# Function to run an example with each command of its console block. The file then holds the
# commands too, as the block does, with an empty line between two of them. A block without a
# command is refused, because the example would never run.
#
# Arguments:
#   $1 - The example's name, for the messages.
#   $2 - Its folder.
#   $3 - The file for its standard input.
#   $4 - The file that takes what it prints.
#
# Usage:
#   run_example_commands 'example 1' "$build_path/example_1" /dev/null "$build_path/example_1.txt";
run_example_commands() {
  local name=$1;
  local run_path=$2;
  local input_file=$3;
  local output_file=$4;
  local lines=();
  local line='';
  local words=();
  local command_count=0;
  local exit_code=0;
  mapfile -t lines <<< "$SHOWN_OUTPUT";
  for line in "${lines[@]}"; do
    if [[ ! "$line" =~ $COMMAND_PATTERN ]]; then
      continue;
    fi;
    command_count=$((command_count + 1));
    line=${line#'$ '};
    if [[ "$line" =~ $SHELL_LETTERS_PATTERN ]]; then
      fail "$name: the check starts the command \"$line\" without a shell, so it needs plain words, without quotes, redirections and variables.";
    fi;
    if [ -s "$output_file" ]; then
      echo '' >> "$output_file";
    fi;
    echo "\$ $line" >> "$output_file";
    read -ra words <<< "$line";
    start_example "$name" "$run_path" "$input_file" "$output_file" "${words[@]:1}" || exit_code=$?;
  done;
  if [ "$command_count" -eq 0 ]; then
    fail "$name has a console block without a command, such as \$ ./my_program, so it can't run.";
  fi;
  return "$exit_code";
}

# Function to run one example in a folder of its own, and to check how it ends. The folder is
# empty, but for the file that the example reads. It is on the standard input too.
#
# Arguments:
#   $1 - The example's name, for the messages.
#   $2 - Its number in the README, from 1.
#   $3 - The folder. The program stands beside it, with .app at the end. The file with .txt
#        takes what it prints.
#
# Usage:
#   with_memory_limit run_example_program 'example 1' 1 "$build_path/example_1";
run_example_program() {
  local name=$1;
  local example_number=$2;
  local run_path=$3;
  local file=${EXAMPLE_FILES[$example_number]:-};
  local input_file='/dev/null';
  local runner='start_example';
  local expected='success';
  local exit_code=0;
  clean_folder "$run_path";
  : > "$run_path.txt";
  if [ -n "$file" ]; then
    input_file="$run_path/$file";
    printf '%s' "${SHOWN_TEXTS[0]}" > "$input_file";
  fi;
  if [ "$SHOWN_KIND" = 'console' ]; then
    runner='run_example_commands';
  fi;

  cd "$run_path" || exit 1;
  "$runner" "$name" "$run_path" "$input_file" "$run_path.txt";
  exit_code=$?;
  cd "$PROJECT_PATH" || exit 1;
  cat "$run_path.txt";

  if [[ " $FAILING_EXAMPLES " == *" $example_number "* ]]; then
    expected='an error';
  fi;
  if [ "$expected" = 'success' ] && [ "$exit_code" -ne 0 ]; then
    fail "$name ended with exit code $exit_code. If it must, name it in FAILING_EXAMPLES.";
  fi;
  if [ "$expected" = 'an error' ] && [ "$exit_code" -eq 0 ]; then
    fail "$name ended without an error, but library.conf names it in FAILING_EXAMPLES.";
  fi;
}

# Function to compare what an example printed with what the README shows. An example that isn't
# compared gets a line in the log with the reason. One that ends with an error is compared when
# the README has all that it needs: its file, or its commands.
#
# Arguments:
#   $1 - The example's name, for the messages.
#   $2 - Its number in the README, from 1.
#   $3 - The file with what it printed.
#
# Usage:
#   compare_example_output 'example 1' 1 "$build_path/example_1.txt";
compare_example_output() {
  local name=$1;
  local example_number=$2;
  local output_file=$3;
  local file=${EXAMPLE_FILES[$example_number]:-};
  local reason=${DIFFERENCE_REASONS[$example_number]:-};
  local shown_text='';
  local printed_text='';
  # Both without the line breaks at their ends, which a sentence can't show.
  shown_text=$(printf '%s' "$SHOWN_OUTPUT");
  printed_text=$(< "$output_file");
  if [ -n "$reason" ]; then
    if [ "$printed_text" = "$shown_text" ]; then
      fail "$name prints what the README shows, but SPECIAL_EXAMPLES of library.conf says that it differs. Take the entry out.";
    fi;
    echo "==> $name isn't compared: $reason";
    return 0;
  fi;
  if [[ "$SHOWN_KIND" != 'console' && -z "$file" && " $FAILING_EXAMPLES " == *" $example_number "* ]]; then
    echo "==> $name isn't compared: it ends with an error here, and FAILING_EXAMPLES names it.";
    return 0;
  fi;
  if [ "$printed_text" = "$shown_text" ]; then
    COMPARED_COUNT=$((COMPARED_COUNT + 1));
    return 0;
  fi;
  if [ "$SHOWN_KIND" = 'nothing' ]; then
    fail "$name prints something, and the README doesn't show it. Write \"It prints:\" behind the example, and a text block with the output.";
  fi;
  diff <(printf '%s\n' "$shown_text") <(printf '%s\n' "$printed_text") >&2;
  fail "$name doesn't print what the README shows. The lines with < are the README's, and those with > are the program's.";
}
