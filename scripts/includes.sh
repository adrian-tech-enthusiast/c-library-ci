#!/bin/bash
#
# @file includes.sh
# @brief Lists the headers that a C file includes and doesn't use, and those out of their order.
#
# A line #include is named when both hold:
# - No name that the header declares stands in the file's code. A word counts as a name
#   wherever it stands, so the script may miss a line that has no use.
# - The file compiles without the line, with gcc and with clang. When the file is a
#   header, each source does too, because one of them may take a name through it.
#
# The names of a header are those of its macros, and each word outside of round
# brackets, with the ones of the headers that it includes itself. Two rules more keep
# lines that have a reason:
# - A public header may pass on the headers of this library and of others to its
#   callers, so only its system headers are looked at.
# - size_t and NULL come with many system headers. For one other than <stddef.h>, they
#   are a use only when no other system header of the file has them.
#
# A line is also named when it stands too far down. The headers of the system come first,
# then those of other libraries, in <>, and then the ones of this library, in "".
#
# clang-tidy is the clang here: the linters job has it anyway (see linters.sh).
#
# The script prints the lines, and ends with 1 when there is one. It also ends with 1,
# and says why, when it can't read a header or when a file doesn't compile as it is:
# then nobody knows what the file needs.
#
# @usage
#   COMPILER=gcc includes.sh include/*.h src/*.c src/*.h tests/*.c tests/*.h -- -std=c11 -Iinclude
#
# Arguments:
#   files    all sources and headers, from the library's folder, which is the current
#            one
#   flags    the compiler's flags that say how to read a file: -std, -I, -D and
#            -march

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

INCLUDE_LINE_PATTERN='^[[:blank:]]*#[[:blank:]]*include[[:blank:]]*(<[^>]+>|"[^"]+")';
# Where the compiler says which file the next lines are from. The number 3 stands
# behind the ones of the system.
MARKER='^# [0-9]+ "';
SYSTEM_MARKER='^# [0-9]+ "[^"]*"( [124])* 3';
# Its own names, and the text that it gets here, are from no file.
NO_FILE_MARKER='^# [0-9]+ "<';
SHARED_NAMES=$'size_t\nNULL';
SHARED_NAME_HEADERS=' <stddef.h> <stdio.h> <stdlib.h> <string.h> <time.h> <wchar.h> ';
# Words that stand in each header, and are no names of it.
C_WORDS=(
  auto break case char const continue default do double else enum extern float for
  goto if inline int long register restrict return short signed sizeof static struct
  switch typedef union unsigned void volatile while
  _Alignas _Alignof _Atomic _Bool _Complex _Generic _Noreturn _Static_assert _Thread_local
  define defined elif endif error ifdef ifndef include line once pragma undef
  _POSIX_C_SOURCE
);

# What clang says itself. Without a check of its own, clang-tidy ends before it reads
# the file. What this one finds is a warning, and those don't count.
TIDY_CHECKS='-*,clang-diagnostic-*,misc-no-recursion';

COMPILER=${COMPILER:-gcc};
TIDY_COMMAND='clang-tidy-21';   # The name that Ubuntu gives it, or the plain one.
if ! command -v "$TIDY_COMMAND" > /dev/null; then
  TIDY_COMMAND='clang-tidy';
fi;
script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/side_by_side.sh" || exit 1;
source "$SCRIPTS_PATH/tokens.sh" || exit 1;
SPLITS_DIRECTIVES=1;

FILES=();
while [ $# -gt 0 ] && [ "$1" != '--' ]; do
  FILES+=("$1");
  shift;
done;
shift;
FLAGS=("$@");

# Function to print each word of a text once, sorted, without the words of C.
#
# It reads the text.
#
# Usage:
#   list_words < names.txt;
list_words() {
  grep -oE '[A-Za-z_][A-Za-z0-9_]*' | sort -u | comm -23 - <(printf '%s\n' "${C_WORDS[@]}" | sort -u);
}

# Function to take the parameters out of a text: each pair of brackets with what is in
# it, from the inside to the outside. Two kinds of brackets hold a name, and only the
# brackets themselves go:
# - those that start with a *, as in int (*compare)(int a);
# - those with others right behind them, as in int (compare)(int a).
#
# It reads the text, and prints it on one line.
#
# Usage:
#   remove_parameters < text.txt;
remove_parameters() {
  local starts_with_star='s/\(\*([^()]*)\)/ \1 /g';
  local stands_before_others='s/\(([^()]*)\)([[:space:]]*\()/ \1 \2/g';
  local holds_parameters='s/\([^()]*\)/ /g';
  tr '\n' ' ' | sed -E ":again; $starts_with_star; $stands_before_others; $holds_parameters; t again";
  echo;
}

# Function to print the names that a part of a preprocessed text declares.
#
# It reads the text.
#
# Usage:
#   list_declared_names < text.txt;
list_declared_names() {
  local text='';
  text=$(cat);
  {
    grep -v '^#' <<< "$text" | remove_parameters;
    sed -nE 's/^#define ([A-Za-z_0-9]+).*/\1/p' <<< "$text";
  } | list_words;
}

# Function to print the lines of a preprocessed text that come from one kind of file.
#
# Arguments:
#   $1 - "system" for the headers of the system, "other" for all others.
#   $2 - The text.
#
# Usage:
#   print_part system "$text" | list_declared_names;
print_part() {
  local wanted_part=$1;
  local text=$2;
  local line='';
  local part='none';
  while IFS= read -r line; do
    if [[ ! "$line" =~ $MARKER ]]; then
      if [ "$part" = "$wanted_part" ]; then
        printf '%s\n' "$line";
      fi;
    elif [[ "$line" =~ $NO_FILE_MARKER ]]; then
      part='none';
    elif [[ "$line" =~ $SYSTEM_MARKER ]]; then
      part='system';
    else
      part='other';
    fi;
  done <<< "$text";
}

# Function to print a header's kind, "system" or "library", and then its names.
#
# A name of the system that a library's header only passes on is no name of that one.
#
# What the compiler says about a header that it can't read goes to a file of its own.
# Before the error, it has printed hundreds of lines with its macros.
#
# Arguments:
#   $1 - The header, with its <> or "".
#   $2 - The folder of the file that includes it.
#
# Usage:
#   list_header_names '<stdio.h>' src > names.txt || return 1;
list_header_names() {
  local header=$1;
  local folder=$2;
  local text='';
  local message='';
  local system_names='';
  local library_files='';
  local error_file="$RESULTS_PATH/error $BASHPID";
  local flags=("${FLAGS[@]}" -D_GNU_SOURCE -w -iquote "$folder");
  text=$(printf '#include %s\n' "$header" | "$COMPILER" "${flags[@]}" -E -dD -x c - 2> "$error_file");
  if [ $? -ne 0 ]; then
    message=$(cat "$error_file");
    echo "Error: the compiler can't read $header: $message" >&2;
    return 1;
  fi;
  system_names=$(print_part system "$text" | list_declared_names);
  library_files=$(grep -E "$MARKER" <<< "$text" | grep -vE "$NO_FILE_MARKER|$SYSTEM_MARKER");
  if [ -n "$library_files" ]; then
    echo 'library';
    print_part other "$text" | list_declared_names | comm -23 - <(echo "$system_names");
  else
    echo 'system';
    echo "$system_names";
  fi;
}

# Function to read a header into $HEADER_KIND and $HEADER_NAMES. What it finds stays in
# a file of $RESULTS_PATH, because most headers are included by many files.
#
# Arguments:
#   $1 - The header, with its <> or "".
#   $2 - The folder of the file that includes it.
#
# Usage:
#   read_header '"csv.h"' src || return 1;
read_header() {
  local header=$1;
  local folder=$2;
  local key="$folder/$header";
  local names_file='';
  # Such a header is the same one from each folder.
  if [[ "$header" == '<'* ]]; then
    key=$header;
  fi;
  names_file="$RESULTS_PATH/names ${key//\//%}";
  if [ ! -f "$names_file" ]; then
    list_header_names "$header" "$folder" > "$names_file.$BASHPID" || return 1;
    mv "$names_file.$BASHPID" "$names_file" || return 1;
  fi;
  {
    IFS= read -r HEADER_KIND;
    HEADER_NAMES=$(cat);
  } < "$names_file";
}

# Function to find the lines #include of a file, from the arrays of tokens.sh. So a line
# that stands in a comment is none.
#
# It fills INCLUDED_HEADERS: the header of each line, with its <> or "", at the place
# that the line has in FILE_LINES.
#
# Usage:
#   find_include_lines;
find_include_lines() {
  local i=0;
  INCLUDED_HEADERS=();
  for i in "${!TOKEN_KINDS[@]}"; do
    if [[ "${TOKEN_KINDS[i]}" = 'directive' && "${TOKEN_TEXTS[i]}" =~ $INCLUDE_LINE_PATTERN ]]; then
      INCLUDED_HEADERS[TOKEN_LINES[i] - 1]=${BASH_REMATCH[1]};
    fi;
  done;
}

# Function to print the words of a file's code, without its lines #include. It reads
# the arrays of tokens.sh.
#
# Usage:
#   used_names=$(list_used_names);
list_used_names() {
  local i=0;
  local include_line=0;
  for i in "${!TOKEN_KINDS[@]}"; do
    if [[ "${TOKEN_KINDS[i]}" = 'directive' && "${TOKEN_TEXTS[i]}" =~ $INCLUDE_LINE_PATTERN ]]; then
      include_line=${TOKEN_LINES[i]};
    elif [ "${TOKEN_KINDS[i]}" = 'word' ] && [ "${TOKEN_LINES[i]}" -ne "$include_line" ]; then
      printf '%s\n' "${TOKEN_TEXTS[i]}";
    fi;
  done | list_words;
}

# Function to tell whether both compilers read a file of a copy of the library.
#
# Arguments:
#   $1 - The folder of the copy.
#   $2 - The file, from there.
#
# Usage:
#   if compiles_in_copy "$copy_path" src/csv.c; then
compiles_in_copy() {
  local copy_path=$1;
  local file=$2;
  local flags=("${FLAGS[@]/#"-I$PWD/include"/"-I$copy_path/include"}");
  "$COMPILER" "${flags[@]}" -Werror -fsyntax-only -x c "$copy_path/$file" > /dev/null 2>&1 || return 1;
  "$TIDY_COMMAND" --quiet --checks="$TIDY_CHECKS" "$copy_path/$file" -- "${flags[@]}" -Werror -x c > /dev/null 2>&1;
}

# Function to tell whether the library compiles with the text in $FILE_LINES in the
# place of a file: that file, and for a header each source too.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   if compiles_with_these_lines tests/test_files.h; then
compiles_with_these_lines() {
  local changed_file=$1;
  local copy_path='';
  local folder='';
  local file='';
  local status=0;
  copy_path=$(mktemp -d "$RESULTS_PATH/copy.XXXXXX") || return 1;
  for folder in include src tests; do
    if [ -d "$folder" ]; then
      cp -r "$folder" "$copy_path/" || return 1;
    fi;
  done;
  printf '%s\n' "${FILE_LINES[@]}" > "$copy_path/$changed_file";
  compiles_in_copy "$copy_path" "$changed_file" || status=1;
  if [[ "$changed_file" == *.h ]]; then
    for file in "${FILES[@]}"; do
      if [ "$status" -eq 0 ] && [[ "$file" == *.c ]]; then
        compiles_in_copy "$copy_path" "$file" || status=1;
      fi;
    done;
  fi;
  rm -rf "$copy_path";
  return "$status";
}

# Function to tell whether another line of $INCLUDED_HEADERS has a system header with
# size_t and NULL.
#
# Arguments:
#   $1 - The header that doesn't count.
#
# Usage:
#   if has_shared_names '<stdio.h>'; then
has_shared_names() {
  local left_out_header=$1;
  local header='';
  for header in "${INCLUDED_HEADERS[@]}"; do
    if [ "$header" != "$left_out_header" ] && [[ "$SHARED_NAME_HEADERS" == *" $header "* ]]; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to tell whether a file has a use for the header in $HEADER_KIND and
# $HEADER_NAMES, by the names in the file.
#
# Arguments:
#   $1 - The file.
#   $2 - The header, with its <> or "".
#   $3 - The names in the file.
#
# Usage:
#   if uses_header src/csv.c '<stdio.h>' "$used_names"; then
uses_header() {
  local file=$1;
  local header=$2;
  local used_names=$3;
  local common_names='';
  if [[ "$file" == include/* && "$HEADER_KIND" = 'library' ]]; then
    return 0;
  fi;
  common_names=$(comm -12 <(echo "$used_names") <(echo "$HEADER_NAMES"));
  if [[ "$HEADER_KIND" = 'system' && "$header" != '<stddef.h>' ]] && has_shared_names "$header"; then
    common_names=$(grep -vxF "$SHARED_NAMES" <<< "$common_names");
  fi;
  [ -n "$common_names" ];
}

# Function to put the place of a header in the order of the lines into $HEADER_PLACE: 0
# for one of the system, 1 for one of another library, and 2 for one of this library.
#
# Arguments:
#   $1 - The header, with its <> or "". read_header() has read it.
#
# Usage:
#   find_header_place '<csv.h>';
find_header_place() {
  local header=$1;
  if [[ "$header" == '"'* ]]; then
    HEADER_PLACE=2;
  elif [ "$HEADER_KIND" = 'library' ]; then
    HEADER_PLACE=1;
  else
    HEADER_PLACE=0;
  fi;
}

# Function to check a file.
#
# A line that is named is taken out before the next one is looked at. So of two headers
# that a file needs for the same name, one stays.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  local file=$1;
  local folder=${file%/*};
  local used_names='';
  local message='';
  local line='';
  local header='';
  local last_place=0;
  local i=0;
  message=$("$COMPILER" "${FLAGS[@]}" -Werror -fsyntax-only -x c "$file" 2>&1);
  if [ $? -ne 0 ]; then
    echo "Error: $file doesn't compile, so nobody knows which headers it needs: $message" >&2;
    return 1;
  fi;
  read_tokens "$file" || return 1;
  find_include_lines;
  used_names=$(list_used_names);
  for i in "${!INCLUDED_HEADERS[@]}"; do
    line=${FILE_LINES[i]};
    header=${INCLUDED_HEADERS[i]};
    read_header "$header" "$folder" || return 1;
    find_header_place "$header";
    if [ "$HEADER_PLACE" -lt "$last_place" ]; then
      echo "$file:$((i + 1)): move this line up: the headers of the system come first, then those of other libraries, then the ones of this library";
    else
      last_place=$HEADER_PLACE;
    fi;
    if uses_header "$file" "$header" "$used_names"; then
      continue;
    fi;
    FILE_LINES[i]='';
    if compiles_with_these_lines "$file"; then
      echo "$file:$((i + 1)): remove this line: the file uses no name of $header, and compiles without it";
      unset 'INCLUDED_HEADERS[i]';
      continue;
    fi;

    # The line stays. Without this look, a compiler that fails anyway would keep them all.
    FILE_LINES[i]=$line;
    if ! compiles_with_these_lines "$file"; then
      echo "Error: gcc and $TIDY_COMMAND don't both read $file as it is, so nobody knows whether it needs $header." >&2;
      return 1;
    fi;
  done;
}

check_side_by_side check_file "${FILES[@]}";
print_results || exit 1;
