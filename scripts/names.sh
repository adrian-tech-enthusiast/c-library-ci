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

# @file names.sh
# @brief Lists the names in C code that are not written the family's way.
#
# Structs, functions, members, variables and files are in snake_case. Macros
# and the values of an enum are in capitals. No name starts with an underscore, and
# no function with is, to, str, mem or wcs and a small letter: C keeps those for the
# compiler and its library. The type of a function ends in _function. A function that
# the files of src/ share says so with _internal_ behind the library's prefix, and no
# other one has that word in its name; a library without src/ has them in its headers. A
# static function in a .c file has neither that word nor the prefix, so nobody takes a call
# of it for one of a public function.
# A program that includes a header gets every name in it, and C has one place for all of them. So
# each public name starts with a prefix of the library: a function, a struct, a union, an enum, the
# name that a typedef makes, a macro, and a value of an enum. A struct can be the prefix itself, such
# as struct json. Two macros have the name of their file: the guard of a header, which style.sh looks
# at, and the one that word_analyzer.h sets for word.h.
# The script reads C files, and the C blocks of a README, and prints each wrong name
# once, where it stands first. It ends with 1 when there is one.
#
# What it can't tell: whether a name all in capitals is a macro or a variable,
# when the type before it comes from a typedef.
#
# @usage
#   names.sh '' 'vector matrix' include/*.h src/*.c README.md
#
# Arguments:
#   $1    - The names to leave out, separated by spaces.
#   $2    - What each public name starts with, separated by spaces: a function, a type, a macro
#           and a value of an enum in include/. Empty leaves this check out, and those of the
#           place of _internal_ and of a static function.
#   $3... - The files.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

# C's own types, which stand before the name of a function or a variable.
declare -A IS_TYPE=(
  [char]=1 [short]=1 [int]=1 [long]=1 [float]=1 [double]=1 [void]=1
  [signed]=1 [unsigned]=1 [size_t]=1
);
FILE_NAME_PATTERN='^[a-z0-9_]+\.[ch]$';
# The names of the formats in <inttypes.h>, such as PRIu64.
FORMAT_PATTERN='^(PRI|SCN)[a-zA-Z]';
# What the functions start with that C's library may get in a later version.
LIBRARY_NAME_PATTERN='^(is|to|str|mem|wcs)[a-z]';
# The linker makes these names for a function that the tests replace.
LINKER_NAME_PATTERN='^__(wrap|real)_';
FUNCTION_TYPE_PATTERN='[^_]_function$';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/tokens.sh" || exit 1;

# Function to print a wrong name, for the script itself: the word "wrong", the name
# and the message, with a tab between them.
#
# Arguments:
#   $1 - The name.
#   $2 - The problem.
#
# Usage:
#   print_wrong_name "$name" 'is a macro: write it in capitals.';
print_wrong_name() {
  local name=$1;
  local problem=$2;
  if [ -z "${IS_ALLOWED[$name]:-}" ]; then
    printf 'wrong\t%s\t%s\n' "$name" "$FILE:$NAME_LINE: $name $problem";
  fi;
}

# Function to report a name, unless it belongs to the compiler: those begin with
# two underscores, or with one and a capital.
#
# Arguments:
#   $1 - The name.
#   $2 - The problem.
#
# Usage:
#   report "$name" 'is a macro: write it in capitals.';
report() {
  local name=$1;
  local problem=$2;
  if [[ "$name" != _[A-Z_]* ]]; then
    print_wrong_name "$name" "$problem";
  fi;
}

# Function to report a name of the library that begins with two underscores.
#
# Arguments:
#   $1 - The name, where it is declared.
#
# Usage:
#   check_underscores __helper;
check_underscores() {
  local name=$1;
  if [[ "$name" == __* && ! "$name" =~ $LINKER_NAME_PATTERN ]]; then
    print_wrong_name "$name" 'starts with two underscores, which C keeps for the compiler: use static, or a prefix of the library.';
  fi;
}

# Function to tell whether a token is a type: one of C's own, or "struct <tag>".
#
# Arguments:
#   $1 - The token, or nothing.
#
# Usage:
#   if is_type "$PREVIOUS"; then
is_type() {
  local token=$1;
  [[ -n "$token" && (-n "${IS_TYPE[$token]:-}" || "$token" == *' '*) ]];
}

# Function to tell whether the next name is declared here: a type stands before it,
# or a type and a *.
#
# Usage:
#   if is_declared; then
is_declared() {
  is_type "$PREVIOUS" || { [ "$PREVIOUS" = '*' ] && is_type "$BEFORE_PREVIOUS"; };
}

# Function to check a name where it stands: the two tokens before it say what it
# is.
#
# Arguments:
#   $1 - The name.
#
# Usage:
#   check_name exampleName;
check_name() {
  local name=$1;
  if [ -n "${IS_ALLOWED[$name]:-}" ]; then
    printf 'used\t%s\n' "$name";
  fi;
  if [[ "$name" == _[a-z]* ]]; then
    report "$name" 'starts with an underscore, which C keeps for itself: use static, or a prefix of the library.';
    return;
  fi;
  if [ "$ENUM_STEP" = 'value' ]; then
    ENUM_STEP='after value';
    if [[ "$name" == *[a-z]* ]]; then
      report "$name" 'is a value of an enum: write it in capitals.';
    elif [ "$IS_IN_FUNCTION" -eq 0 ]; then
      check_prefix "$name" 'value of an enum';
    fi;
    return;
  fi;

  if is_declared || [[ "$PREVIOUS" == 'struct' || "$PREVIOUS" == 'union' || "$PREVIOUS" == 'enum' ]]; then
    check_underscores "$name";
  fi;

  # Every other rule is about a capital.
  if [[ "$name" != *[A-Z]* ]]; then
    return;
  fi;
  if [[ "$PREVIOUS" == 'struct' || "$PREVIOUS" == 'union' || "$PREVIOUS" == 'enum' ]]; then
    report "$name" "is the name of a type, after \"$PREVIOUS\": write it in snake_case.";
    return;
  fi;
  if [[ "$name" == *[a-z]* && ! "$name" =~ $FORMAT_PATTERN ]]; then
    report "$name" 'has capitals and small letters: write it in snake_case.';
    return;
  fi;
  if [[ "$name" != [A-Z]* ]]; then
    return;
  fi;
  if is_declared; then
    report "$name" 'is a function or a variable: write it in snake_case.';
  fi;
}

# Function to check that a public name starts with one of the library's prefixes.
#
# Arguments:
#   $1 - The name.
#   $2 - What it names: "function", "type", "struct", "union", "enum", "macro" or "value of an enum".
#
# Usage:
#   check_prefix "$PREVIOUS" 'function';
check_prefix() {
  local name=$1;
  local kind=$2;
  local pattern=$TYPE_PATTERN;
  local prefixes=$FUNCTION_PREFIXES;
  if [ "$kind" = 'function' ]; then
    pattern=$PREFIX_PATTERN;
  elif [[ "$kind" == 'macro' || "$kind" == 'value of an enum' ]]; then
    pattern=${PREFIX_PATTERN^^};
    prefixes=${FUNCTION_PREFIXES^^};
  fi;
  # Without a prefix, the pattern is empty and fits each name.
  if [[ "$FILE" != include/* || "$name" =~ $pattern ]]; then
    return;
  fi;
  report "$name" "is a public $kind: start it with a prefix of the library, $prefixes.";
}

# Function to check the name of a struct, a union or an enum where a header defines it, or says
# that there is one. Where it is only used, it can be one of another library.
#
# Arguments:
#   $1 - The token behind the name.
#
# Usage:
#   check_tag '{';
check_tag() {
  local token=$1;
  local kind=${PREVIOUS%% *};
  if [[ "$PREVIOUS" != *' '* || "$IS_IN_FUNCTION" -eq 1 || ("$token" != '{' && "$token" != ';') ]]; then
    return;
  fi;
  check_prefix "${PREVIOUS#* }" "$kind";
}

# Function to check the name of a function's type.
#
# Arguments:
#   $1 - The name.
#
# Usage:
#   check_type_name csv_row_function;
check_type_name() {
  local name=$1;
  check_prefix "$name" 'type';
  if [[ ! "$name" =~ $FUNCTION_TYPE_PATTERN ]]; then
    report "$name" 'is the type of a function: end its name with _function.';
  fi;
}

# Function to check the word _internal_ in the name of a function. The one that a
# header in src/ declares has it behind the library's prefix, and no other one has it. A
# library without src/ can't hide a function, so one in its headers may have the word: it
# tells a caller to leave it alone.
#
# Arguments:
#   $1 - The name.
#
# Usage:
#   check_internal_name csv_internal_read_cell;
check_internal_name() {
  local name=$1;
  local right_name="${FUNCTION_PREFIXES%% *}_internal_read()";
  if [[ "$FILE" == src/*.h ]]; then
    if [[ -n "$INTERNAL_PATTERN" && ! "$name" =~ $INTERNAL_PATTERN ]]; then
      report "$name" "is shared by the files of src/: write _internal_ behind the prefix, as in $right_name.";
    fi;
  elif [[ "$name" == *_internal_* && "$FILE" == include/* && "$HAS_SOURCES" -eq 1 ]]; then
    report "$name" 'is a public function: leave _internal_ out of its name.';
  elif [[ "$name" == *_internal_* && "$FILE" == include/* ]]; then
    if [[ -n "$INTERNAL_PATTERN" && ! "$name" =~ $INTERNAL_PATTERN ]]; then
      report "$name" "has _internal_ in another place: write it right behind the prefix, as in $right_name.";
    fi;
  elif [[ "$name" == *_internal_* && "$IS_STATIC" -eq 1 ]]; then
    report "$name" 'is static, so no other file calls it: leave _internal_ out of its name.';
  fi;
}

# Function to check that the name of a static function doesn't begin with a prefix of the
# library. In a header, a static function is one for other files, so it has the prefix.
# When the name has _internal_ too, only the message about that word is printed.
#
# Arguments:
#   $1 - The name.
#
# Usage:
#   check_static_name read_cell;
check_static_name() {
  local name=$1;
  if [[ "$IS_STATIC" -eq 0 || "$FILE" != *.c || -z "$PREFIX_PATTERN" ]]; then
    return;
  fi;
  if [[ "$name" =~ $PREFIX_PATTERN ]]; then
    report "$name" 'is static, so no other file calls it: leave the prefix of the library out of its name.';
  fi;
}

# Function to find the function that a parenthesis belongs to. It is a name after
# its type, outside every other parenthesis. After "typedef" it can be the name of
# a type, and the token after the parenthesis tells: see follow_typedef().
#
# Usage:
#   check_parenthesis;
check_parenthesis() {
  if [[ "$BRACES" -gt 0 || "$PARENTHESES" -gt 0 || "$PREVIOUS" != [A-Za-z_]* ]]; then
    return;
  fi;
  if [[ "$BEFORE_PREVIOUS" != [A-Za-z_]* && "$BEFORE_PREVIOUS" != '*' ]]; then
    return;
  fi;
  if [ -z "$TYPEDEF_STEP" ]; then
    check_prefix "$PREVIOUS" 'function';
    check_internal_name "$PREVIOUS";
    check_static_name "$PREVIOUS";
    if [[ "$PREVIOUS" =~ $LIBRARY_NAME_PATTERN ]]; then
      report "$PREVIOUS" "starts with ${BASH_REMATCH[1]} and a small letter, which C keeps for its own library: start it with ${BASH_REMATCH[1]}_ or with another word.";
    fi;
  elif [ "$BEFORE_PREVIOUS" != 'typedef' ]; then
    # Right after "typedef" stands a type, as in "typedef _Atomic(int) name".
    FUNCTION_TYPE=$PREVIOUS;
    FUNCTION_TYPE_LINE=$NAME_LINE;
  fi;
}

# Function to find the name of a function's type. It stands in the first
# parenthesis after a *, as in "typedef int (*name)(int)", or before that
# parenthesis, as in "typedef int name(int)". What stands in braces is a field.
#
# Arguments:
#   $1 - The token.
#
# Usage:
#   follow_typedef '(';
follow_typedef() {
  local token=$1;
  if [ "$BRACES" -gt 0 ]; then
    return;
  fi;
  if [ "$token" = 'typedef' ]; then
    TYPEDEF_STEP='start';
    FUNCTION_TYPE='';
  elif [ "$token" = ';' ]; then
    if [[ "$TYPEDEF_STEP" == 'start' && "$PREVIOUS" == [A-Za-z_]* ]]; then
      check_prefix "$PREVIOUS" 'type';
    fi;
    TYPEDEF_STEP='';
  elif [[ "$TYPEDEF_STEP" == 'start' && "$PREVIOUS" == '(' && "$token" == '*' ]]; then
    TYPEDEF_STEP='pointer';
  elif [[ "$TYPEDEF_STEP" == 'start' && "$PREVIOUS" == '(' && -n "$FUNCTION_TYPE" ]]; then
    TYPEDEF_STEP='end';
    NAME_LINE=$FUNCTION_TYPE_LINE;
    check_type_name "$FUNCTION_TYPE";
  elif [[ "$TYPEDEF_STEP" == 'pointer' && "$token" == [A-Za-z_]* && "$token" != 'const' ]]; then
    TYPEDEF_STEP='end';
    check_type_name "$token";
  fi;
}

# Function to follow the values of an enum, the word static, and the depth of the code. What stands
# in the braces of a function belongs to this function alone.
#
# Arguments:
#   $1 - The token.
#
# Usage:
#   follow '{';
follow() {
  local token=$1;
  if [ "$token" = 'enum' ]; then
    ENUM_STEP='name';
    ENUM_PARENTHESES=$PARENTHESES;
  elif [[ "$ENUM_STEP" == 'name' && "$token" == '{' ]]; then
    ENUM_STEP='value';
  elif [[ "$ENUM_STEP" == 'name' && "$token" != [A-Za-z_]* ]]; then
    ENUM_STEP='';
  elif [[ "$ENUM_STEP" == 'after value' && "$token" == ',' && "$PARENTHESES" -eq "$ENUM_PARENTHESES" ]]; then
    ENUM_STEP='value';
  elif [ "$token" = '}' ]; then
    ENUM_STEP='';
  fi;
  if [[ "$BRACES" -eq 0 && "$token" == 'static' ]]; then
    IS_STATIC=1;
  elif [[ "$token" == ';' || "$token" == '}' ]]; then
    IS_STATIC=0;
  fi;
  if [ "$BRACES" -eq 0 ]; then
    # Only the braces of a function stand behind a parenthesis.
    IS_IN_FUNCTION=0;
    if [ "$PREVIOUS" = ')' ]; then
      IS_IN_FUNCTION=1;
    fi;
  fi;
  case "$token" in
    '{') BRACES=$((BRACES + 1)) ;;
    '}') BRACES=$((BRACES - 1)) ;;
    '(') PARENTHESES=$((PARENTHESES + 1)) ;;
    ')') PARENTHESES=$((PARENTHESES - 1)) ;;
  esac;
}

# Function to remember a token as the one before the next. A struct and its tag
# are one token, the type.
#
# Arguments:
#   $1 - The token.
#
# Usage:
#   remember int;
remember() {
  local token=$1;
  if [[ "$PREVIOUS" == 'struct' || "$PREVIOUS" == 'union' || "$PREVIOUS" == 'enum' ]] && [[ "$token" == [A-Za-z_]* ]]; then
    PREVIOUS="$PREVIOUS $token";
    return;
  fi;
  BEFORE_PREVIOUS=$PREVIOUS;
  PREVIOUS=$token;
}

# Function to check a token of a line that starts with #. Its first word says what
# the others are. They are not code of the file yet, so nothing follows them.
#
# Arguments:
#   $1 - The token.
#
# Usage:
#   check_directive_token 'EXAMPLE_LIMIT';
check_directive_token() {
  local token=$1;
  case "$DIRECTIVE_STEP" in
    'word')
      DIRECTIVE_STEP='code';
      case "$token" in
        'include' | 'error' | 'warning' | 'pragma') DIRECTIVE_STEP='text' ;;
        'define') DIRECTIVE_STEP='macro' ;;
        'ifndef') DIRECTIVE_STEP='guard' ;;
        [A-Za-z_]*) check_name "$token" ;;
      esac;
      ;;
    'guard')
      # The first one of a header is its guard.
      DIRECTIVE_STEP='code';
      GUARD=${GUARD:-$token};
      check_name "$token";
      ;;
    'macro')
      DIRECTIVE_STEP='code';
      if [ -n "${IS_ALLOWED[$token]:-}" ]; then
        printf 'used\t%s\n' "$token";
      fi;
      check_underscores "$token";
      if [[ "$token" == *[a-z]* ]]; then
        report "$token" 'is a macro: write it in capitals.';
      elif [[ "$token" != "$GUARD" && "$token" != "${ANALYZER_MACRO^^}" ]]; then
        check_prefix "$token" 'macro';
      fi;
      ;;
    'code')
      if [[ "$token" == [A-Za-z_]* ]]; then
        check_name "$token";
      fi;
      ;;
  esac;
}

# Function to check the names of the code in FILE_LINES.
#
# Usage:
#   check_code;
check_code() {
  local index=0;
  local token='';
  local new_lines='';
  local directive_end=0;
  PREVIOUS='';
  BEFORE_PREVIOUS='';
  ENUM_STEP='';
  TYPEDEF_STEP='';
  IS_STATIC=0;
  IS_IN_FUNCTION=0;
  BRACES=0;
  PARENTHESES=0;
  split_lines;
  for index in "${!TOKEN_KINDS[@]}"; do
    token=${TOKEN_TEXTS[index]};
    NAME_LINE=$((TOKEN_LINES[index] + LINES_ABOVE));
    case "${TOKEN_KINDS[index]}" in
      'comment') continue ;;
      'directive')
        new_lines=${token//[!$'\n']/};
        directive_end=$((NAME_LINE + ${#new_lines}));
        DIRECTIVE_STEP='word';
        continue;
        ;;
      'string' | 'character') token='"' ;;
    esac;
    if [ "$NAME_LINE" -le "$directive_end" ]; then
      check_directive_token "$token";
      continue;
    fi;
    if [ "$token" = '(' ]; then
      check_parenthesis;
    elif [[ "$token" == [A-Za-z_]* ]]; then
      check_name "$token";
    fi;
    follow_typedef "$token";
    check_tag "$token";
    follow "$token";
    remember "$token";
  done;
}

# Function to check one file, and to print what report() and check_name() say.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  FILE=$1;
  local file_name=${FILE##*/};
  GUARD='';
  ANALYZER_MACRO=${file_name%_analyzer.h}_FOR_ANALYZER;
  read_plain_lines "$FILE" || return 1;
  if [ "${#FILE_LINES[@]}" -eq 0 ]; then
    return;
  fi;
  if [[ "$FILE" != *.md && ! "$file_name" =~ $FILE_NAME_PATTERN ]]; then
    NAME_LINE=1;
    report "$file_name" 'is a file: write its name in snake_case.';
  fi;
  check_each_block "$FILE" check_code;
}

ALLOWED_NAMES=$1;
FUNCTION_PREFIXES=$2;
shift 2;
declare -A IS_ALLOWED=();
for name in $ALLOWED_NAMES; do
  IS_ALLOWED[$name]=1;
done;
PREFIX_PATTERN='';
TYPE_PATTERN='';
INTERNAL_PATTERN='';
for prefix in $FUNCTION_PREFIXES; do
  PREFIX_PATTERN+="${PREFIX_PATTERN:+|}$prefix";
done;
if [ -n "$PREFIX_PATTERN" ]; then
  INTERNAL_PATTERN="^($PREFIX_PATTERN)_internal_[a-z0-9]";
  TYPE_PATTERN="^($PREFIX_PATTERN)(_|\$)";
  PREFIX_PATTERN="^($PREFIX_PATTERN)_";
fi;

# A library without src/ has only headers.
HAS_SOURCES=0;
for file in "$@"; do
  if [[ "$file" == src/* ]]; then
    HAS_SOURCES=1;
  fi;
done;

# A directive's tokens are needed here one by one.
SPLITS_DIRECTIVES=1;
check_side_by_side check_file "$@";

# Print each wrong name once, where it stands first in the order of the files.
exit_code=0;
declare -A is_printed=();
declare -A is_used=();
while IFS=$'\t' read -r kind name text; do
  if [ "$kind" = 'used' ]; then
    is_used[$name]=1;
  elif [ -z "${is_printed[$name]:-}" ]; then
    is_printed[$name]=1;
    echo "$text";
    exit_code=1;
  fi;
done < <(print_results);
for name in $ALLOWED_NAMES; do
  if [ -z "${is_used[$name]:-}" ]; then
    echo "library.conf: ALLOWED_NAMES holds $name, which is not in the code.";
    exit_code=1;
  fi;
done;
exit "$exit_code";
