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

# @file types.sh
# @brief Lists where a function for float or long double differs from the one for double.
#
# C has no way to write a function once for all three types without a macro. So a header
# can have it three times: name() for double, namef() for float and namel() for long
# double. A change in one of them belongs into the other two. The script writes the
# function for double as it should stand for the other type, and compares that with what
# is there:
#   - the other type stands in place of double, also in a comment
#   - each function it calls has the letter too, when it has these forms: those of
#     math.h, such as expf(), and those of the libraries
#   - a number with a point or an exponent ends in F or L, and DBL_MAX is FLT_MAX or
#     LDBL_MAX
#
# It compares line by line. In a comment, each sentence is a line, because "long double"
# is longer than "double", and the lines break at other places. A formula in a comment
# may keep exp().
#
# The three may stand in different headers, such as num.h and num_float.h.
#
# When only two of the three functions are there, the third one is a difference too. A
# function whose code isn't in a header isn't compared.
#
# Some differences are meant, such as a sum of floats that is a double. The library's
# list names them, each one with its reason. The script ends with 1 when a difference is
# missing in the list, or when a line of the list fits none.
#
# @usage
#   types.sh <the library's list> include/*.h

# Each byte is a character.
export LC_ALL=C;

LINE_FORM='<file> | <function> | <what it has> | <what it should have> | <the reason>';
NOTHING='nothing';   # What stands in the place of a line that only one function has.

# The start of a function whose code follows. A statement stands on one line, and so does this.
FUNCTION_PATTERN='^[A-Za-z][A-Za-z0-9_ *]*[ *]([A-Za-z_][A-Za-z0-9_]*)\(.*\) \{$';
WORD_PATTERN='^[A-Za-z_][A-Za-z0-9_]*';
# What has neither a word nor a number, a text or a comment in it.
MARKS_PATTERN="^([^][A-Za-z0-9_.\"'/]|[][])+";
# A number that is no integer, without a letter at its end. The second one is 0x1p-3.
DECIMAL_PATTERN='^([0-9]+\.[0-9]*|\.[0-9]+)([eE][+-]?[0-9]+)?$|^[0-9]+[eE][+-]?[0-9]+$';
HEXADECIMAL_PATTERN='^0[xX][0-9A-Fa-f.]+[pP][+-]?[0-9]+$';

# How each type is written. The letter is the end of a function's name.
declare -A TYPE_NAMES=([f]='float' [l]='long double');
declare -A NUMBER_ENDS=([f]='F' [l]='L');
declare -A LIMIT_STARTS=([f]='FLT_' [l]='LDBL_');

# The functions of math.h that have the three forms, which are all but isnan() and the
# others that take each type.
declare -A IS_MATH_FUNCTION=();
for name in acos acosh asin asinh atan atan2 atanh cbrt ceil copysign cos cosh erf erfc exp exp2 \
  expm1 fabs fdim floor fma fmax fmin fmod frexp hypot ilogb ldexp lgamma llrint llround log \
  log10 log1p log2 logb lrint lround modf nan nearbyint nextafter nexttoward pow remainder \
  remquo rint round scalbln scalbn sin sinh sqrt tan tanh tgamma trunc; do
  IS_MATH_FUNCTION[$name]=1;
done;

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/tokens.sh" || exit 1;

# Function to read the headers into HEADER_LINES, one after the other.
#
# It fills HEADERS with their names, and HEADER_STARTS with the index of the first line of
# each.
#
# Arguments:
#   $1... - The headers.
#
# Usage:
#   read_headers include/num.h include/num_float.h;
read_headers() {
  local header='';
  HEADERS=("$@");
  HEADER_LINES=();
  HEADER_STARTS=();
  for header in "${HEADERS[@]}"; do
    read_file_lines "$header" || exit 1;
    HEADER_STARTS+=("${#HEADER_LINES[@]}");
    HEADER_LINES+=("${FILE_LINES[@]}");
  done;
}

# Function to find the functions of HEADER_LINES whose code is there.
#
# It fills NAMES, and by the name the indexes of three lines: STARTS, the first line of
# its comment, HEADS, its own first line, and ENDS, its last one.
#
# Usage:
#   find_functions;
find_functions() {
  local index=0;
  local line='';
  local name='';
  local comment_start='';
  NAMES=();
  for index in "${!HEADER_LINES[@]}"; do
    line=${HEADER_LINES[index]};
    if [ -n "$name" ]; then
      if [ "$line" = '}' ]; then
        ENDS[$name]=$index;
        NAMES+=("$name");
        name='';
        comment_start='';
      fi;
    elif [[ "$line" =~ $FUNCTION_PATTERN ]]; then
      name=${BASH_REMATCH[1]};
      HEADS[$name]=$index;
      STARTS[$name]=${comment_start:-$index};
    elif [[ "$line" == '/**'* ]]; then
      comment_start=$index;
    fi;
  done;
}

# Function to write a word as it should stand for another type.
#
# Arguments:
#   $1 - The word.
#   $2 - The word before it.
#   $3 - Whether it is called: 1 when a ( follows.
#   $4 - Whether it stands in a comment: 1 or 0.
#
# Outputs:
#   It adds the word to CONVERTED.
#
# Usage:
#   convert_word exp return 1 0;
convert_word() {
  local word=$1;
  local word_before=$2;
  local is_called=$3;
  local is_comment=$4;
  case "$word" in
    'double' | 'doubles')
      if [ "$word_before" != 'long' ]; then
        word=${word/double/${TYPE_NAMES[$LETTER]}};
      fi;
      ;;
    'DBL_'*) word=${LIMIT_STARTS[$LETTER]}${word#DBL_} ;;
    'HUGE_VAL') word+=${NUMBER_ENDS[$LETTER]} ;;
    *)
      if [ "$is_called" -eq 1 ] && has_form "$word" "$is_comment"; then
        word+=$LETTER;
      fi;
      ;;
  esac;
  CONVERTED+=$word;
}

# Function to tell whether a function that is called has a form for the other type: the
# headers have it, or it is one of math.h, or the function for the other type calls it. In
# a comment, a function of math.h can be a formula.
#
# Arguments:
#   $1 - The function's name.
#   $2 - Whether it stands in a comment: 1 or 0.
#
# Usage:
#   if has_form exp 0; then
has_form() {
  local name=$1;
  local is_comment=$2;
  if [ -n "${IS_MATH_FUNCTION[$name]:-}" ]; then
    [ "$is_comment" -eq 0 ];
    return;
  fi;
  [[ -n "${HEADS[$name$LETTER]:-}" || "$OTHER_TEXT" == *[!A-Za-z0-9_]"$name$LETTER("* ]];
}

# Function to write a line for the other type into CONVERTED.
#
# Arguments:
#   $1 - The line, without the marks of a comment.
#   $2 - Whether it is a comment: 1 or 0.
#
# Usage:
#   convert_line 'return 0.5 * exp(x);' 0;
convert_line() {
  local rest=$1;
  local is_comment=$2;
  local part='';
  local word_before='';
  local is_called=0;
  CONVERTED='';
  while [ -n "$rest" ]; do
    if [[ "$rest" =~ $WORD_PATTERN ]]; then
      part=${BASH_REMATCH[0]};
      is_called=0;
      if [[ "${rest:${#part}}" == '('* ]]; then
        is_called=1;
      fi;
      convert_word "$part" "$word_before" "$is_called" "$is_comment";
      word_before=$part;
      rest=${rest:${#part}};
      continue;
    fi;
    if [[ "$is_comment" -eq 0 && "$rest" == '//'* ]]; then
      is_comment=1;
    fi;
    if [[ "$rest" =~ $NUMBER_PATTERN || "$rest" =~ $MARKS_PATTERN ]]; then
      part=${BASH_REMATCH[0]};
    elif [[ "$is_comment" -eq 0 ]] && [[ "$rest" =~ $STRING_PATTERN ]]; then
      part=${BASH_REMATCH[0]};
    else
      part=${rest:0:1};
    fi;
    CONVERTED+=$part;
    if [[ "$is_comment" -eq 0 ]] && [[ "$part" =~ $DECIMAL_PATTERN || "$part" =~ $HEXADECIMAL_PATTERN ]]; then
      CONVERTED+=${NUMBER_ENDS[$LETTER]};
    fi;
    rest=${rest:${#part}};
  done;
}

# Function to write the formulas of a comment with the functions for double, so that
# expf(-x) and exp(-x) are the same there.
#
# Arguments:
#   $1 - The sentence.
#
# Outputs:
#   It sets PLAIN_SENTENCE.
#
# Usage:
#   write_plain_formulas 'expf(-x) is never negative.';
write_plain_formulas() {
  local rest=$1;
  local before='';
  local name='';
  PLAIN_SENTENCE='';
  while [[ "$rest" == *"$LETTER("* ]]; do
    before=${rest%%"$LETTER("*};
    name=${before##*[!A-Za-z0-9_]};
    PLAIN_SENTENCE+=$before;
    if [ -z "${IS_MATH_FUNCTION[$name]:-}" ]; then
      PLAIN_SENTENCE+=$LETTER;
    fi;
    PLAIN_SENTENCE+='(';
    rest=${rest#*"$LETTER("};
  done;
  PLAIN_SENTENCE+=$rest;
}

# Function to keep the sentence that was read, if there is one.
#
# Usage:
#   end_sentence;
end_sentence() {
  if [ -n "$SENTENCE" ]; then
    PART_TEXTS+=("$SENTENCE");
    PART_LINES+=("$SENTENCE_LINE");
    PART_IS_COMMENT+=(1);
  fi;
  SENTENCE='';
}

# Function to add a line of a comment to the sentence before it. A sentence ends with its
# mark in front of a capital letter, and in front of a tag such as @param.
#
# Arguments:
#   $1 - The line, without the marks of a comment.
#   $2 - Its index.
#
# Usage:
#   add_comment_line 'The number. It can be infinite.' 12;
add_comment_line() {
  local line=$1;
  local index=$2;
  local words=();
  local word='';
  read -r -a words <<< "$line";
  if [[ "${words[0]:-}" == '@'* ]]; then
    end_sentence;
  fi;
  for word in "${words[@]}"; do
    if [[ "$SENTENCE" == *[.:?!] && "$word" == [A-Z]* ]]; then
      end_sentence;
    fi;
    if [ -z "$SENTENCE" ]; then
      SENTENCE=$word;
      SENTENCE_LINE=$index;
    else
      SENTENCE+=" $word";
    fi;
  done;
}

# Function to split a function with its comment into the parts that are compared: the
# sentences of the comments and the lines of the code.
#
# It fills PART_TEXTS, PART_LINES with the indexes of the lines, and PART_IS_COMMENT.
#
# Arguments:
#   $1 - The function's name.
#
# Usage:
#   split_function activation_sigmoidf;
split_function() {
  local name=$1;
  local index=0;
  local line='';
  PART_TEXTS=();
  PART_LINES=();
  PART_IS_COMMENT=();
  SENTENCE='';
  for ((index = STARTS[$name]; index <= ENDS[$name]; index++)); do
    line=${HEADER_LINES[index]};
    line=${line#"${line%%[![:blank:]]*}"};
    if [ "$index" -lt "${HEADS[$name]}" ]; then
      line=${line#'/**'};
      line=${line%'*/'};
      add_comment_line "${line#'*'}" "$index";
    elif [[ "$line" == '//'* ]]; then
      add_comment_line "${line#'//'}" "$index";
    else
      end_sentence;
      if [ -n "$line" ]; then
        PART_TEXTS+=("$line");
        PART_LINES+=("$index");
        PART_IS_COMMENT+=(0);
      fi;
    fi;
  done;
}

# Function to print a difference for the script itself: the line where it is, and how the
# list names it, with a tab between them.
#
# Arguments:
#   $1 - The index of the line.
#   $2 - The function.
#   $3 - What it has.
#   $4 - What it should have.
#
# Usage:
#   print_difference 12 num_sumf 'double sum = 0.0;' 'float sum = 0.0F;';
print_difference() {
  local index=$1;
  local name=$2;
  local found_text=$3;
  local wanted_text=$4;
  local header=$((${#HEADERS[@]} - 1));
  while [ "${HEADER_STARTS[header]}" -gt "$index" ]; do
    header=$((header - 1));
  done;
  printf '%s\t%s | %s | %s | %s\n' "$((index - HEADER_STARTS[header] + 1))" "${HEADERS[header]}" "$name" "$found_text" "$wanted_text";
}

# Function to print the lines that stand between two equal ones. The first line of one
# function belongs to the first one of the other, and so on, but a line of code never
# belongs to a comment.
#
# Arguments:
#   $1 - The function.
#   $2 - The index of the first line that it has there.
#   $3 - The index after the last one.
#   $4 - The index of the first line that it should have.
#   $5 - The index after the last one.
#
# Usage:
#   print_differences num_sumf 4 5 4 5;
print_differences() {
  local name=$1;
  local found=$2;
  local found_end=$3;
  local wanted=$4;
  local wanted_end=$5;
  local index=0;
  local found_text='';
  local wanted_text='';
  while [[ "$found" -lt "$found_end" || "$wanted" -lt "$wanted_end" ]]; do
    # What is missing belongs in front of the next line. There is one, because both functions
    # end with a }.
    index=${PART_LINES[found]};
    found_text=$NOTHING;
    wanted_text=$NOTHING;
    if [ "$found" -lt "$found_end" ]; then
      found_text=${PART_TEXTS[found]};
    fi;
    if [ "$wanted" -lt "$wanted_end" ]; then
      wanted_text=${WANTED_TEXTS[wanted]};
    fi;
    if [[ "$found" -lt "$found_end" && "$wanted" -lt "$wanted_end" && "${PART_IS_COMMENT[found]}" -ne "${WANTED_IS_COMMENT[wanted]}" ]]; then
      # The comment stands alone.
      if [ "${PART_IS_COMMENT[found]}" -eq 1 ]; then
        wanted_text=$NOTHING;
      else
        found_text=$NOTHING;
      fi;
    fi;
    print_difference "$index" "$name" "$found_text" "$wanted_text";
    if [ "$found_text" != "$NOTHING" ]; then
      found=$((found + 1));
    fi;
    if [ "$wanted_text" != "$NOTHING" ]; then
      wanted=$((wanted + 1));
    fi;
  done;
}

# Function to compare a function for another type with the one for double.
#
# Arguments:
#   $1 - The name of the one for double.
#
# Usage:
#   LETTER=f;
#   compare_functions num_sum;
compare_functions() {
  local name=$1;
  local index=0;
  local marks='';
  local found=0;
  local wanted=0;
  local found_start=0;
  local wanted_start=0;
  local found_plain=();
  local other_name=$name$LETTER;
  local start=${STARTS[$other_name]};
  OTHER_TEXT="${HEADER_LINES[*]:start:ENDS[$other_name] - start}";
  WANTED_TEXTS=();
  split_function "$name";
  for index in "${!PART_TEXTS[@]}"; do
    convert_line "${PART_TEXTS[index]}" "${PART_IS_COMMENT[index]}";
    WANTED_TEXTS+=("$CONVERTED");
  done;
  WANTED_IS_COMMENT=("${PART_IS_COMMENT[@]}");
  split_function "$other_name";
  for index in "${!PART_TEXTS[@]}"; do
    PLAIN_SENTENCE=${PART_TEXTS[index]};
    if [ "${PART_IS_COMMENT[index]}" -eq 1 ]; then
      write_plain_formulas "${PART_TEXTS[index]}";
    fi;
    found_plain+=("$PLAIN_SENTENCE");
  done;

  # One letter for each line: = for an equal one, - for one that only the first text has, and
  # + for one that only the second one has.
  marks=$(diff --unchanged-line-format='=' --old-line-format='-' --new-line-format='+' <(printf '%s\n' "${WANTED_TEXTS[@]}") <(printf '%s\n' "${found_plain[@]}"));
  if [ $? -gt 1 ]; then
    fail "cannot compare $name() with $other_name().";
  fi;
  for ((index = 0; index <= ${#marks}; index++)); do
    case "${marks:index:1}" in
      '-') wanted=$((wanted + 1)) ;;
      '+') found=$((found + 1)) ;;
      *)
        print_differences "$other_name" "$found_start" "$found" "$wanted_start" "$wanted";
        found=$((found + 1));
        wanted=$((wanted + 1));
        found_start=$found;
        wanted_start=$wanted;
        ;;
    esac;
  done;
}

# Function to tell whether the first line of a function has the type that its name says.
#
# Arguments:
#   $1 - The function's name.
#   $2 - The type: double, float or long double.
#
# Usage:
#   if has_type num_sumf float; then
has_type() {
  local name=$1;
  local type=$2;
  local line='';
  if [ -z "${HEADS[$name]:-}" ]; then
    return 1;
  fi;
  line=${HEADER_LINES[HEADS[$name]]};
  if [ "$type" = 'double' ]; then
    line=${line//long double/};
  fi;
  [[ "$line" =~ (^|[^A-Za-z0-9_])"$type"([^A-Za-z0-9_]|$) ]];
}

# Function to print the function that is missing beside two others.
#
# Arguments:
#   $1 - The name of the missing one.
#   $2 - Its type.
#   $3 - The name of one that is there.
#
# Usage:
#   print_missing num_suml 'long double' num_sum;
print_missing() {
  local name=$1;
  local type=$2;
  local other_name=$3;
  print_difference "${HEADS[$other_name]}" "$name" "$NOTHING" "$other_name() for $type";
}

# Function to find those of the three functions that are there and have their types. It sets
# TYPED_NAMES.
#
# Arguments:
#   $1 - The name of the one for double.
#
# Usage:
#   find_typed_names num_sum;
find_typed_names() {
  local name=$1;
  TYPED_NAMES=();
  if has_type "$name" 'double'; then
    TYPED_NAMES+=("$name");
  fi;
  for LETTER in f l; do
    if has_type "$name$LETTER" "${TYPE_NAMES[$LETTER]}"; then
      TYPED_NAMES+=("$name$LETTER");
    fi;
  done;
}

# Function to find the names that stand for three functions. They belong together when at
# least two of them are there and have their types: another function can end in f too. It sets
# FORM_NAMES to the names of those for double.
#
# Usage:
#   find_forms;
find_forms() {
  local name='';
  local names=();
  local -A is_seen=();
  FORM_NAMES=();

  # Without the function for double, the other two have to name it.
  for name in "${NAMES[@]}"; do
    names+=("$name" "${name%[fl]}");
  done;
  for name in "${names[@]}"; do
    if [ -n "${is_seen[$name]:-}" ]; then
      continue;
    fi;
    is_seen[$name]=1;
    find_typed_names "$name";
    if [ "${#TYPED_NAMES[@]}" -ge 2 ]; then
      FORM_NAMES+=("$name");
    fi;
  done;
}

# Function to compare the three functions that a name stands for.
#
# Arguments:
#   $1 - The name of the one for double.
#
# Usage:
#   compare_forms num_sum;
compare_forms() {
  local name=$1;
  if [ -z "${HEADS[$name]:-}" ]; then
    find_typed_names "$name";
    print_missing "$name" 'double' "${TYPED_NAMES[0]}";
    return;
  fi;
  for LETTER in f l; do
    if [ -z "${HEADS[$name$LETTER]:-}" ]; then
      print_missing "$name$LETTER" "${TYPE_NAMES[$LETTER]}" "$name";
    else
      compare_functions "$name";
    fi;
  done;
}

# Function to read the library's list, if it has one.
#
# It fills ENTRY_NUMBERS and ENTRY_TEXTS with the lines that name a difference, and sets
# IS_ENTRY_USED to 0 for each.
#
# Arguments:
#   $1 - The file with the list.
#
# Usage:
#   read_list .github/types.txt;
read_list() {
  local list_file=$1;
  local index=0;
  ENTRY_NUMBERS=();
  ENTRY_TEXTS=();
  IS_ENTRY_USED=();
  if [ ! -f "$list_file" ]; then
    return;
  fi;
  read_file_lines "$list_file" || exit 1;
  for index in "${!FILE_LINES[@]}"; do
    if [[ ! "${FILE_LINES[index]}" =~ ^[[:blank:]]*(#|$) ]]; then
      ENTRY_NUMBERS+=("$((index + 1))");
      ENTRY_TEXTS+=("${FILE_LINES[index]}");
      IS_ENTRY_USED+=(0);
    fi;
  done;
}

# Function to find the line of the list for a difference. Of two equal differences, each
# one takes a line of its own.
#
# Arguments:
#   $1 - The difference, as the list names it.
#
# Outputs:
#   It marks the line of the list as used. It returns 1 when there is none.
#
# Usage:
#   use_entry "$difference";
use_entry() {
  local difference=$1;
  local index=0;
  for index in "${!ENTRY_TEXTS[@]}"; do
    if [[ "${IS_ENTRY_USED[index]}" -eq 0 && "${ENTRY_TEXTS[index]} | " == "$difference | "* ]]; then
      IS_ENTRY_USED[index]=1;
      ENTRY_REASONS[index]=${ENTRY_TEXTS[index]#"$difference"};
      return 0;
    fi;
  done;
  return 1;
}

declare -A STARTS=();
declare -A HEADS=();
declare -A ENDS=();

LIST_FILE=$1;
shift;
read_headers "$@";
find_functions;
find_forms;
check_side_by_side compare_forms "${FORM_NAMES[@]}";
differences=$(print_results);
read_list "$LIST_FILE";
ENTRY_REASONS=();   # What stands behind the difference in a line of the list.

exit_code=0;
while IFS=$'\t' read -r number difference; do
  if [ -z "$number" ] || use_entry "$difference"; then
    continue;
  fi;
  if [ "$exit_code" -eq 0 ]; then
    echo "What differs from the function for double, and $LIST_FILE doesn't name. Each line says what the function has, and what it should have:";
    exit_code=1;
  fi;
  echo "  ${difference%%' | '*}:$number: ${difference#*' | '}";
done <<< "$differences";
for index in "${!ENTRY_TEXTS[@]}"; do
  if [ "${IS_ENTRY_USED[index]}" -eq 0 ]; then
    problem="no difference fits this line. Remove it, or write it as $LINE_FORM";
  elif [[ "${ENTRY_REASONS[index]}" =~ ^[|[:blank:]]*$ ]]; then
    problem='write the reason at the end, after a |';
  else
    continue;
  fi;
  echo "$LIST_FILE:${ENTRY_NUMBERS[index]}: $problem: ${ENTRY_TEXTS[index]}";
  exit_code=1;
done;
exit "$exit_code";
