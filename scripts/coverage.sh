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

# @file coverage.sh
# @brief Lists the lines and branches of a library that its tests never run.
#
# gcov counts how often each line of a compiled source ran, and each way out of
# a condition. The script adds up the counts of all the sources, and prints how
# much of each file in src/ and include/ ran and each place that didn't. The
# library keeps a list of the places it knows, with the reason for each one, and
# two badges for its README: its C standard, and the percentage that ran. The
# script ends with 1 when a place is missing in the list, or when the list or a
# badge is out of date. With "write" it writes them.
#
# @usage
#   coverage.sh <library folder> <library name> <C standard> <gcov's counts> [write]

# A letter is a byte, and the files have the same order on every machine.
export LC_ALL=C;

LIBRARY_PATH=$1;
LIBRARY_NAME=$2;
LIBRARY_STANDARD=$3;
COUNTS_FILE=$4;
ACTION=${5:-};

LIST_NAME='.github/coverage.txt';   # The known places, from the library's folder.
FIRST_REASON='no test yet';         # The reason of a place that "write" adds.
LINE_FORM="<file> | <function> | <the line's text> | <the reason>";
LIST_HEADER=(
  "# The lines and branches that no test runs; c-library-ci's README explains the check."
  "# $LINE_FORM"
);
SOURCE_MARK='        -:    0:Source:';   # gcov writes it before the counts of each file.

LANGUAGE_NAME='.github/language.svg';   # The badge with the C standard.
COVERAGE_NAME='.github/coverage.svg';   # The badge with the percentage.
LABEL_WIDTH=61;                         # The left part of a badge, the word "coverage", in pixels.
# The width of a sign in 11-pixel Verdana, and of the space around a text. bash
# has whole numbers only, so these are tenths of a pixel.
PERCENT_SIGN_WIDTH=118;
DIGIT_WIDTH=70;
LETTER_WIDTH=90;
SPACE_WIDTH=100;
BLUE='#007ec6';
GREEN='#4c1';
YELLOW='#dfb317';
ORANGE='#fe7d37';
YELLOW_PERCENTAGE=90;                   # From here on yellow, and orange below.

FILE_NAMES=();   # The measured files, sorted, from the library's folder.

# What gcov counted. A line is named by its file and its number, src/example.c:16,
# and a way out of it by its place in the line too, src/example.c:16:0.
declare -A RELATIVE_NAMES;   # Each file's name from the library's folder, by the path that gcov writes.
declare -A LAST_NUMBERS;     # The number of the last line of code in each measured file.
declare -A FUNCTION_NAMES;   # The function that starts on a line.
declare -A LINE_TEXTS;       # The text of a line of code.
declare -A LINE_RUNS;        # How often a line of code ran.
declare -A WAY_COUNTS;       # How many ways go out of a line of code.
declare -A WAY_RUNS;         # How often a way was taken.

# The lines of code, one after the other. The same index means the same line.
CODE_FILES=();
CODE_NUMBERS=();
CODE_FUNCTIONS=();
CODE_TEXTS=();
CODE_WAYS=();       # How many ways go out of it.
CODE_WAYS_RUN=();   # How many of them were taken.
CODE_PROBLEMS=();   # What did not run; empty when everything did.
CODE_ENTRIES=();    # The index of its line in the list; empty when it has none.
declare -A FIRST_INDEXES;   # Where the lines of a file start in the arrays above.
declare -A END_INDEXES;     # Where they end: the index after the last one.

# The lines of the library's list.
LIST_LINES=();        # All of them, the comments too.
ENTRY_NUMBERS=();     # From here on only those that name a place. This is the line's number.
ENTRY_CONTENTS=();
ENTRY_FILES=();
ENTRY_FUNCTIONS=();
ENTRY_TEXTS=();
ENTRY_REASONS=();
ENTRY_STATES=();      # "gone" without such a line of code, "used" with a place that did not run, "left" otherwise.

# The badges.
BADGE_NAMES=();
BADGE_VALUES=();
BADGE_IMAGES=();      # How the README shows each one.
BADGE_PICTURES=();

# Function to take the spaces around a text away.
#
# Arguments:
#   $1 - The name of the variable with the text.
#
# Usage:
#   trim content;
trim() {
  local -n trimmed_text=$1;
  trimmed_text=${trimmed_text#"${trimmed_text%%[![:space:]]*}"};
  trimmed_text=${trimmed_text%"${trimmed_text##*[![:space:]]}"};
}

# Function to say whether a line of the list is a comment.
#
# Arguments:
#   $1 - The line.
#
# Usage:
#   if is_comment "$line"; then
is_comment() {
  local content=$1;
  trim content;
  [[ "$content" == '#'* ]];
}

# Function to find the name of a source in the library, and to say whether it
# is measured: only the files in src/ and include/ are.
#
# Arguments:
#   $1 - The path that gcov writes.
#
# Usage:
#   if is_measured "$source_path"; then
is_measured() {
  local source_path=$1;
  local name='';
  if [ -z "${RELATIVE_NAMES[$source_path]:-}" ]; then
    name=$(realpath --canonicalize-missing --no-symlinks --relative-to="$LIBRARY_PATH" "$source_path");
    RELATIVE_NAMES[$source_path]=$name;
  fi;
  name=${RELATIVE_NAMES[$source_path]};
  [[ "$name" == src/* || "$name" == include/* ]];
}

# Function to add the count of a line of code. A function in a header has its
# lines in each source that includes it.
#
# Arguments:
#   $1 - The line's file.
#   $2 - The line's number.
#   $3 - The count, as gcov writes it.
#   $4 - The line's text.
#
# Usage:
#   add_line src/example.c 16 '3*' '  return 1;';
add_line() {
  local name=$1;
  local number=$2;
  local count=$3;
  local text=$4;
  local key="$name:$number";
  # A star means that a part of the line did not run. The ways out of it say
  # so too.
  count=${count%'*'};
  if [ "$count" = '#####' ] || [ "$count" = '=====' ]; then
    count=0;
  fi;
  LINE_RUNS[$key]=$((${LINE_RUNS[$key]:-0} + count));
  LINE_TEXTS[$key]=$text;
  WAY_COUNTS[$key]=${WAY_COUNTS[$key]:-0};
  if [ "$number" -gt "${LAST_NUMBERS[$name]}" ]; then
    LAST_NUMBERS[$name]=$number;
  fi;
}

# Function to add the count of a way out of a line.
#
# Arguments:
#   $1 - The line, such as src/example.c:16.
#   $2 - The way's place in the line; the first one is 0.
#   $3 - What gcov writes about it.
#
# Usage:
#   add_way src/example.c:16 0 'branch  0 taken 2 (fallthrough)';
add_way() {
  local key=$1;
  local position=$2;
  local description=$3;
  local count=0;
  if [[ "$description" =~ ' taken '([0-9]+) ]]; then
    count=${BASH_REMATCH[1]};
  fi;
  WAY_RUNS[$key:$position]=$((${WAY_RUNS[$key:$position]:-0} + count));
  if [ "$position" -ge "${WAY_COUNTS[$key]}" ]; then
    WAY_COUNTS[$key]=$((position + 1));
  fi;
}

# Function to read gcov's text into the arrays above.
#
# Arguments:
#   $1 - The file with the text.
#
# Usage:
#   read_counts counts.txt;
read_counts() {
  local counts_file=$1;
  # The count, the number and the text. A - for the count means no code.
  local line_pattern='^ *(-|[0-9]+\*?|#####|=====): *([0-9]+):(.*)$';
  local line='';
  local source_path='';
  local name='';
  local function_name='';
  local key='';
  local position=0;
  while IFS= read -r line || [ -n "$line" ]; do
    # The counts of a file follow its name.
    if [[ "$line" == "$SOURCE_MARK"* ]]; then
      source_path=${line#"$SOURCE_MARK"};
      name='';
      if is_measured "$source_path"; then
        name=${RELATIVE_NAMES[$source_path]};
        LAST_NUMBERS[$name]=${LAST_NUMBERS[$name]:-0};
      fi;
    elif [ -z "$name" ]; then
      continue;

    # The ways out of a line stand after it, and a function's name before its
    # first line.
    elif [[ "$line" == 'branch '* ]]; then
      add_way "$key" "$position" "$line";
      position=$((position + 1));
    elif [[ "$line" == 'function '* ]]; then
      function_name=${line#function };
      function_name=${function_name%% *};
    elif [[ "$line" =~ $line_pattern ]]; then
      key="$name:${BASH_REMATCH[2]}";
      position=0;
      if [ -n "$function_name" ]; then
        FUNCTION_NAMES[$key]=$function_name;
        function_name='';
      fi;
      if [ "${BASH_REMATCH[1]}" != '-' ]; then
        add_line "$name" "${BASH_REMATCH[2]}" "${BASH_REMATCH[1]}" "${BASH_REMATCH[3]}";
      fi;
    fi;
  done < "$counts_file";
}

# Function to add a line of code to the arrays with the lines in order, and to
# say what did not run of it.
#
# Arguments:
#   $1 - The line's file.
#   $2 - The line's number.
#   $3 - The function that holds it.
#
# Usage:
#   list_line src/example.c 16 example_repeat;
list_line() {
  local name=$1;
  local number=$2;
  local function_name=$3;
  local key="$name:$number";
  local text=${LINE_TEXTS[$key]};
  local way_count=${WAY_COUNTS[$key]};
  local taken_count=0;
  local position=0;
  local problem='';
  for ((position = 0; position < way_count; position++)); do
    if [ "${WAY_RUNS[$key:$position]}" -gt 0 ]; then
      taken_count=$((taken_count + 1));
    fi;
  done;

  # The ways out of a line that never ran are part of it.
  if [ "${LINE_RUNS[$key]}" -eq 0 ]; then
    problem='never run';
  elif [ "$taken_count" -lt "$way_count" ]; then
    problem='one way never taken';
  fi;
  trim text;
  CODE_FILES+=("$name");
  CODE_NUMBERS+=("$number");
  CODE_FUNCTIONS+=("$function_name");
  CODE_TEXTS+=("$text");
  CODE_WAYS+=("$way_count");
  CODE_WAYS_RUN+=("$taken_count");
  CODE_PROBLEMS+=("$problem");
  CODE_ENTRIES+=('');
}

# Function to put the lines of code in order, by file and number.
#
# Usage:
#   list_code;
list_code() {
  local name='';
  local function_name='';
  local last_number=0;
  local number=0;
  if [ "${#LAST_NUMBERS[@]}" -gt 0 ]; then
    mapfile -t FILE_NAMES < <(printf '%s\n' "${!LAST_NUMBERS[@]}" | sort);
  fi;
  for name in "${FILE_NAMES[@]}"; do
    FIRST_INDEXES[$name]=${#CODE_FILES[@]};
    function_name='';
    last_number=${LAST_NUMBERS[$name]};
    for ((number = 1; number <= last_number; number++)); do
      # A function never stands inside another one, so a line belongs to the
      # last one that started.
      function_name=${FUNCTION_NAMES[$name:$number]:-$function_name};
      if [ -n "${LINE_RUNS[$name:$number]:-}" ]; then
        list_line "$name" "$number" "$function_name";
      fi;
    done;
    END_INDEXES[$name]=${#CODE_FILES[@]};
  done;
}

# Function to find the text that a line of the list names, among the function's
# lines of code. A text can hold a | too, so the code says where it ends.
#
# Arguments:
#   $1 - The file that the line names.
#   $2 - The function that it names.
#   $3 - The rest of the line: the text, and the reason after a |.
#
# Outputs:
#   The text; nothing when the code has no such line.
#
# Usage:
#   text=$(find_text src/example.c example_add 'return 1; | no test yet');
find_text() {
  local name=$1;
  local function_name=$2;
  local rest=$3;
  local end_index=${END_INDEXES[$name]:-0};
  local index=${FIRST_INDEXES[$name]:-0};
  local text='';
  local longest_text='';
  for ((; index < end_index; index++)); do
    text=${CODE_TEXTS[index]};
    if [ "${CODE_FUNCTIONS[index]}" != "$function_name" ] || [ "${#text}" -le "${#longest_text}" ]; then
      continue;
    fi;
    if [[ "$rest" == "$text" || "$rest" == "$text |"* ]]; then
      longest_text=$text;
    fi;
  done;
  printf '%s' "$longest_text";
}

# Function to add a line of the list to the arrays above.
#
# Arguments:
#   $1 - The line's number.
#   $2 - The line, without the spaces around it.
#
# Usage:
#   add_entry 3 'src/example.c | example_add | return 1; | no test yet';
add_entry() {
  local number=$1;
  local content=$2;
  local name='';
  local function_name='';
  local rest='';
  local text='';
  local reason='';
  local state='gone';
  if [[ "$content" == *' | '*' | '* ]]; then
    name=${content%%' | '*};
    rest=${content#*' | '};
    function_name=${rest%%' | '*};
    rest=${rest#*' | '};
    text=$(find_text "$name" "$function_name" "$rest");
  fi;
  if [ -n "$text" ]; then
    state='left';
    reason=${rest#"$text"};
    reason=${reason#' |'};
    trim reason;
  fi;
  ENTRY_NUMBERS+=("$number");
  ENTRY_CONTENTS+=("$content");
  ENTRY_FILES+=("$name");
  ENTRY_FUNCTIONS+=("$function_name");
  ENTRY_TEXTS+=("$text");
  ENTRY_REASONS+=("$reason");
  ENTRY_STATES+=("$state");
}

# Function to read the library's list, if it has one.
#
# Arguments:
#   $1 - The file with the list.
#
# Usage:
#   read_list .github/coverage.txt;
read_list() {
  local list_file=$1;
  local index=0;
  local content='';
  if [ ! -f "$list_file" ]; then
    return;
  fi;
  mapfile -t LIST_LINES < "$list_file";
  for index in "${!LIST_LINES[@]}"; do
    content=${LIST_LINES[index]};
    trim content;
    if [ -n "$content" ] && ! is_comment "$content"; then
      add_entry "$((index + 1))" "$content";
    fi;
  done;
}

# Function to say whether a line of the list names a line of code.
#
# Arguments:
#   $1 - The index of the list's line.
#   $2 - The index of the line of code.
#
# Usage:
#   if names_line "$entry" "$index"; then
names_line() {
  local entry=$1;
  local index=$2;
  if [ "${ENTRY_FILES[entry]}" != "${CODE_FILES[index]}" ]; then
    return 1;
  fi;
  if [ "${ENTRY_FUNCTIONS[entry]}" != "${CODE_FUNCTIONS[index]}" ]; then
    return 1;
  fi;
  [ "${ENTRY_TEXTS[entry]}" = "${CODE_TEXTS[index]}" ];
}

# Function to give each place that did not run its line of the list. Of two
# equal lines of code, each one takes a line of its own.
#
# Usage:
#   match_places;
match_places() {
  local index=0;
  local entry=0;
  for index in "${!CODE_FILES[@]}"; do
    if [ -z "${CODE_PROBLEMS[index]}" ]; then
      continue;
    fi;
    for entry in "${!ENTRY_NUMBERS[@]}"; do
      if [ "${ENTRY_STATES[entry]}" = 'left' ] && names_line "$entry" "$index"; then
        CODE_ENTRIES[index]=$entry;
        ENTRY_STATES[entry]='used';
        break;
      fi;
    done;
  done;
}

# Function to print a share in percent, with one decimal. It is rounded down,
# so that 100.0% means all.
#
# Arguments:
#   $1 - What is counted: lines or branches.
#   $2 - How many ran.
#   $3 - How many there are.
#
# Outputs:
#   The share, such as: lines 95.8% of 24.
#
# Usage:
#   line_share=$(describe_share lines 23 24);
describe_share() {
  local word=$1;
  local ran_count=$2;
  local count=$3;
  local share=0;
  if [ "$count" -eq 0 ]; then
    echo "no $word";
    return;
  fi;
  share=$((ran_count * 1000 / count));
  echo "$word $((share / 10)).$((share % 10))% of $count";
}

# Function to print how much of some lines ran. It leaves the lower percentage
# of lines and branches, whole and rounded down, in $PERCENTAGE.
#
# Arguments:
#   $1 - The name of what the lines are: a file or the library.
#   $2 - The index of the first line.
#   $3 - The index after the last one.
#
# Usage:
#   print_shares src/example.c 0 24;
print_shares() {
  local name=$1;
  local first_index=$2;
  local end_index=$3;
  local line_count=$((end_index - first_index));
  local ran_count=0;
  local way_count=0;
  local taken_count=0;
  local index=0;
  local line_share='';
  local way_share='';
  for ((index = first_index; index < end_index; index++)); do
    if [ "${CODE_PROBLEMS[index]}" != 'never run' ]; then
      ran_count=$((ran_count + 1));
    fi;
    way_count=$((way_count + CODE_WAYS[index]));
    taken_count=$((taken_count + CODE_WAYS_RUN[index]));
  done;
  line_share=$(describe_share lines "$ran_count" "$line_count");
  way_share=$(describe_share branches "$taken_count" "$way_count");
  echo "$name: $line_share, $way_share";

  # Without any code, nothing is left out.
  PERCENTAGE=100;
  if [ "$line_count" -gt 0 ]; then
    PERCENTAGE=$((ran_count * 100 / line_count));
  fi;
  if [ "$way_count" -gt 0 ] && [ "$((taken_count * 100 / way_count))" -lt "$PERCENTAGE" ]; then
    PERCENTAGE=$((taken_count * 100 / way_count));
  fi;
}

# Function to print the SVG of a text with its shadow.
#
# Arguments:
#   $1 - The middle of the text, in tenths of a pixel from the left.
#   $2 - The text.
#
# Outputs:
#   The SVG.
#
# Usage:
#   label_text=$(draw_text 305 coverage);
draw_text() {
  local center=$1;
  local text=$2;
  center="$((center / 10)).$((center % 10))";
  echo "<text x=\"$center\" y=\"15\" fill=\"#010101\" fill-opacity=\".3\">$text</text><text x=\"$center\" y=\"14\">$text</text>";
}

# Function to print how wide the part of a badge with a text is.
#
# Arguments:
#   $1 - The text.
#
# Outputs:
#   The width in whole pixels, rounded up.
#
# Usage:
#   value_width=$(find_width 94%);
find_width() {
  local text=$1;
  local width=$SPACE_WIDTH;
  local index=0;
  for ((index = 0; index < ${#text}; index++)); do
    case "${text:index:1}" in
      %) width=$((width + PERCENT_SIGN_WIDTH)) ;;
      [0-9]) width=$((width + DIGIT_WIDTH)) ;;
      *) width=$((width + LETTER_WIDTH)) ;;
    esac;
  done;
  echo "$(((width + 9) / 10))";
}

# Function to print the SVG of a flat badge: the label on gray, unless it is
# empty, and the value on a color.
#
# Arguments:
#   $1 - The label: coverage, or empty.
#   $2 - The value.
#   $3 - The color.
#
# Outputs:
#   The SVG.
#
# Usage:
#   picture=$(draw_badge coverage 94% "$YELLOW");
draw_badge() {
  local label=$1;
  local value=$2;
  local color=$3;
  local value_width=0;
  local width=0;
  local title=$value;
  local parts='';
  local texts='';
  value_width=$(find_width "$value");
  if [ -z "$label" ]; then
    width=$value_width;
    parts="<rect width=\"$value_width\" height=\"20\" fill=\"$color\"/>";
    texts=$(draw_text "$((value_width * 5))" "$value");
  else
    width=$((LABEL_WIDTH + value_width));
    title="$label: $value";
    parts="<rect width=\"$LABEL_WIDTH\" height=\"20\" fill=\"#555\"/><rect x=\"$LABEL_WIDTH\" width=\"$value_width\" height=\"20\" fill=\"$color\"/>";
    texts=$(draw_text "$((LABEL_WIDTH * 5))" "$label");
    texts+=$(draw_text "$((LABEL_WIDTH * 10 + value_width * 5))" "$value");
  fi;
  cat <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="20" role="img" aria-label="$title">
  <title>$title</title>
  <linearGradient id="shade" x2="0" y2="100%"><stop offset="0" stop-color="#bbb" stop-opacity=".1"/><stop offset="1" stop-opacity=".1"/></linearGradient>
  <clipPath id="round"><rect width="$width" height="20" rx="3"/></clipPath>
  <g clip-path="url(#round)">$parts<rect width="$width" height="20" fill="url(#shade)"/></g>
  <g fill="#fff" text-anchor="middle" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-size="11">$texts</g>
</svg>
SVG
}

# Function to make the badges that belong to the library as it is now.
#
# Arguments:
#   $1 - The C standard, such as c11.
#   $2 - The percentage that ran.
#
# Usage:
#   make_badges c11 94;
make_badges() {
  local language=${1^^};
  local percentage=$2;
  local color=$ORANGE;
  local language_picture='';
  local coverage_picture='';
  if [ "$percentage" -eq 100 ]; then
    color=$GREEN;
  elif [ "$percentage" -ge "$YELLOW_PERCENTAGE" ]; then
    color=$YELLOW;
  fi;
  language_picture=$(draw_badge '' "$language" "$BLUE");
  coverage_picture=$(draw_badge coverage "$percentage%" "$color");
  BADGE_NAMES=("$LANGUAGE_NAME" "$COVERAGE_NAME");
  BADGE_VALUES=("$language" "$percentage%");
  BADGE_IMAGES=("![$language]($LANGUAGE_NAME)" "![coverage]($COVERAGE_NAME)");
  BADGE_PICTURES=("$language_picture" "$coverage_picture");
}

# Function to print the places that did not run under a title, each with its
# reason if it has one. Without such a place it prints nothing.
#
# Arguments:
#   $1 - "known" for the places that the list names, "unknown" for the others.
#   $2 - The title.
#
# Usage:
#   print_places known 'Known places:';
print_places() {
  local kind=$1;
  local title=$2;
  local index=0;
  local entry='';
  local place_kind='';
  local reason='';
  for index in "${!CODE_FILES[@]}"; do
    entry=${CODE_ENTRIES[index]};
    place_kind='unknown';
    reason='';
    if [ -n "$entry" ]; then
      place_kind='known';
      reason=${ENTRY_REASONS[entry]};
    fi;
    if [ -z "${CODE_PROBLEMS[index]}" ] || [ "$place_kind" != "$kind" ]; then
      continue;
    fi;

    # The title stands above the first place.
    if [ -n "$title" ]; then
      echo "$title";
      title='';
    fi;
    printf '%s\n' "  ${CODE_FILES[index]}:${CODE_NUMBERS[index]}: ${CODE_PROBLEMS[index]}: ${CODE_TEXTS[index]}${reason:+   ($reason)}";
  done;
}

# Function to print the places that did not run, and what is wrong with the
# list. It fails when a place is not in the list, or a line of it is wrong.
#
# Usage:
#   check_list;
check_list() {
  local status=0;
  local index=0;
  local problem='';
  print_places known "Known places, from $LIST_NAME:";
  print_places unknown "Places that no test runs, and that $LIST_NAME doesn't name:";
  for index in "${!CODE_FILES[@]}"; do
    if [ -n "${CODE_PROBLEMS[index]}" ] && [ -z "${CODE_ENTRIES[index]}" ]; then
      status=1;
    fi;
  done;
  for index in "${!ENTRY_NUMBERS[@]}"; do
    if [ "${ENTRY_STATES[index]}" = 'gone' ]; then
      problem="the code has no such line. Remove it, or write it as $LINE_FORM";
    elif [ "${ENTRY_STATES[index]}" = 'left' ]; then
      problem='the tests run this place now. Remove the line';
    elif [ -z "${ENTRY_REASONS[index]}" ]; then
      problem='write the reason at the end, after a |';
    else
      continue;
    fi;
    printf '%s\n' "$LIST_NAME:${ENTRY_NUMBERS[index]}: $problem: ${ENTRY_CONTENTS[index]}";
    status=1;
  done;
  return "$status";
}

# Function to print each badge that is out of date. It fails when there is one.
#
# Usage:
#   check_badges;
check_badges() {
  local status=0;
  local index=0;
  local badge_file='';
  local badge_lines=();
  local picture_lines=();
  for index in "${!BADGE_NAMES[@]}"; do
    badge_file="$LIBRARY_PATH/${BADGE_NAMES[index]}";
    badge_lines=();
    if [ -f "$badge_file" ]; then
      mapfile -t badge_lines < "$badge_file";
    fi;
    mapfile -t picture_lines <<< "${BADGE_PICTURES[index]}";
    if [ "${badge_lines[*]@Q}" != "${picture_lines[*]@Q}" ]; then
      echo "${BADGE_NAMES[index]}: this isn't the badge for ${BADGE_VALUES[index]}. Draw it with .github/build.sh coverage write";
      status=1;
    fi;
  done;
  return "$status";
}

# Function to print each badge that the README doesn't show. It fails when there
# is one.
#
# Usage:
#   check_readme;
check_readme() {
  local readme_file="$LIBRARY_PATH/README.md";
  local readme_text='';
  local status=0;
  local image='';
  if [ -f "$readme_file" ]; then
    readme_text=$(< "$readme_file");
  fi;
  for image in "${BADGE_IMAGES[@]}"; do
    if [[ "$readme_text" != *"$image"* ]]; then
      echo "README.md: show the badge in the table below the title: $image";
      status=1;
    fi;
  done;
  return "$status";
}

# Function to write the list again, with a line for each place that did not run.
# The comments and the reasons that are there stay.
#
# Arguments:
#   $1 - The file with the list.
#
# Usage:
#   write_list .github/coverage.txt;
write_list() {
  local list_file=$1;
  local lines=();
  local line='';
  local index=0;
  local entry='';
  local reason='';
  local place_count=0;
  for index in "${!ENTRY_NUMBERS[@]}"; do
    if [ "${ENTRY_STATES[index]}" != 'used' ]; then
      printf '%s\n' "Removed from $LIST_NAME: ${ENTRY_CONTENTS[index]}";
    fi;
  done;
  for line in "${LIST_LINES[@]}"; do
    if is_comment "$line"; then
      lines+=("$line");
    fi;
  done;
  if [ "${#lines[@]}" -eq 0 ]; then
    lines=("${LIST_HEADER[@]}");
  fi;

  # One line for each place.
  for index in "${!CODE_FILES[@]}"; do
    if [ -z "${CODE_PROBLEMS[index]}" ]; then
      continue;
    fi;
    reason='';
    entry=${CODE_ENTRIES[index]};
    if [ -n "$entry" ]; then
      reason=${ENTRY_REASONS[entry]};
    fi;
    lines+=("${CODE_FILES[index]} | ${CODE_FUNCTIONS[index]} | ${CODE_TEXTS[index]} | ${reason:-$FIRST_REASON}");
    place_count=$((place_count + 1));
  done;
  if [ "$place_count" -eq 0 ]; then
    echo "Every line and branch runs: $LIST_NAME isn't needed.";
    rm -f "$list_file" || exit 1;
    return;
  fi;
  printf '%s\n' "${lines[@]}" > "$list_file" || exit 1;
  echo "$LIST_NAME has $place_count place(s) now.";
}

# Function to write the badges.
#
# Usage:
#   write_badges;
write_badges() {
  local index=0;
  for index in "${!BADGE_NAMES[@]}"; do
    printf '%s\n' "${BADGE_PICTURES[index]}" > "$LIBRARY_PATH/${BADGE_NAMES[index]}" || exit 1;
    echo "${BADGE_NAMES[index]} shows ${BADGE_VALUES[index]} now.";
  done;
}

# Print how much of each file ran, and of the library.
read_counts "$COUNTS_FILE";
list_code;
for file_name in "${FILE_NAMES[@]}"; do
  print_shares "$file_name" "${FIRST_INDEXES[$file_name]}" "${END_INDEXES[$file_name]}";
done;
print_shares "$LIBRARY_NAME" 0 "${#CODE_FILES[@]}";

# Compare the places that did not run with the library's list.
read_list "$LIBRARY_PATH/$LIST_NAME";
match_places;
make_badges "$LIBRARY_STANDARD" "$PERCENTAGE";

# Write the list and the badges. The README is written by hand, so this only
# says what it lacks.
if [ "$ACTION" = 'write' ]; then
  write_list "$LIBRARY_PATH/$LIST_NAME";
  write_badges;
  check_readme;
  exit 0;
fi;

# Or check them. Each check prints what it finds, so all three run.
exit_code=0;
check_list || exit_code=1;
check_badges || exit_code=1;
check_readme || exit_code=1;
exit "$exit_code";
