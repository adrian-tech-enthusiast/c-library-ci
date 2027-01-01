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

# @file calls.sh
# @brief Lists the calls of risky functions outside the one place for them.
#
# A risky function allocates, opens a file, prints, or reads a number. A library
# that names its job in library.conf, with the reason, may call it. The others
# take that library. Some functions are left out everywhere.
#
# The script looks in two ways. "source" reads the C files, also the lines that
# an #if leaves out. "compiled" reads what the compiler made of them, where
# neither a macro nor a pointer hides a function. Both print each place with its
# file and line, and what to do there, and end with 1 when there is one.
#
# @usage
#   calls.sh source <jobs> <files>
#   calls.sh compiled <jobs> <folder> <sources>
#
# Arguments:
#   jobs     the jobs of the library, separated by spaces, such as
#            "MEMORY_CALLS CLOCK_CALLS"; empty when it has none
#   files    the C files, from the library's folder
#   folder   the folder with an object for each source: src/reader.o in it for
#            src/reader.c. They are compiled with -g -O0 -fno-builtin
#            -ffunction-sections -fdata-sections, so that each call keeps its name,
#            its function and its line
#   sources  the C files that the objects come from, from the library's folder

# Each byte is a character.
export LC_ALL=C;

# The functions of each job. Its name is the setting that allows them. First come those of C11, then those of POSIX.
declare -A JOB_FUNCTIONS=(
  [MEMORY_CALLS]='malloc calloc realloc aligned_alloc free posix_memalign reallocarray mmap munmap'
  [FILE_CALLS]='fopen freopen fclose remove rename tmpfile tmpnam mkdir stat opendir readdir open openat creat close fdopen fileno unlink rmdir link symlink readlink realpath lstat fstat chmod truncate ftruncate fsync fdatasync flock lockf fcntl mkstemp mkdtemp closedir scandir'
  [STREAM_CALLS]='fread fgets fgetc getc getchar ungetc fwrite fputs fputc putc fseek ftell fgetpos fsetpos read write pread pwrite lseek getline getdelim fseeko ftello'
  [MESSAGE_CALLS]='printf fprintf vprintf vfprintf puts putchar perror dprintf vdprintf'
  [NUMBER_CALLS]='strtod strtof strtold strtol strtoll strtoul strtoull strtoimax strtoumax'
  [RANDOM_CALLS]='rand srand rand_r drand48 lrand48 getrandom getentropy'
  [CLOCK_CALLS]='time clock localtime gmtime mktime timespec_get clock_gettime clock_getres gettimeofday localtime_r gmtime_r'
  [SURROUNDINGS_CALLS]='getenv setlocale setenv unsetenv putenv localeconv newlocale uselocale sysconf getcwd chdir umask getpid gethostname uname isatty getrlimit setrlimit sigaction sigprocmask dup dup2 pipe fork execv execve execvp execl execlp popen pclose waitpid kill'
  [THREAD_CALLS]='thrd_create thrd_join thrd_detach pthread_create pthread_join pthread_detach'
);
# What to do without such a function.
declare -A JOB_ADVICE=(
  [MEMORY_CALLS]='take liballocator'
  [FILE_CALLS]='take libfile'
  [STREAM_CALLS]='take libfile'
  [MESSAGE_CALLS]='return the error, or take liblogger'
  [NUMBER_CALLS]='take libstr'
  [RANDOM_CALLS]='take libprng'
  [CLOCK_CALLS]='take libdatetime, or let the program give the time'
  [SURROUNDINGS_CALLS]='leave that to the program, or let it give the value'
  [THREAD_CALLS]='take libparallel'
);
# The functions for nobody, not even for a test, and what to do instead.
declare -A BANNED_FUNCTIONS=(
  [gets]='it writes past the end of its block. Read with fgets().'
  [sprintf]='it writes past the end of its block. Use snprintf().'
  [vsprintf]='it writes past the end of its block. Use vsnprintf().'
  [gcvt]='it writes past the end of its block. Use snprintf().'
  [strcpy]='it writes past the end of its block. Use memcpy() with the length.'
  [strcat]='it writes past the end of its block. Use memcpy() with the length.'
  [strncpy]='it can leave a text without its end. Use memcpy() with the length.'
  [strncat]='its number is not the size of the block. Use memcpy() with the length.'
  [strtok]='it changes its text and keeps it between calls. Search with strchr().'
  [atoi]='it gives 0 for a text that is no number. Take libstr.'
  [atol]='it gives 0 for a text that is no number. Take libstr.'
  [atoll]='it gives 0 for a text that is no number. Take libstr.'
  [atof]='it gives 0 for a text that is no number. Take libstr.'
  [scanf]='it says nothing about a number that is too large. Take libstr.'
  [fscanf]='it says nothing about a number that is too large. Take libstr.'
  [sscanf]='it says nothing about a number that is too large. Take libstr.'
  [vscanf]='it says nothing about a number that is too large. Take libstr.'
  [vfscanf]='it says nothing about a number that is too large. Take libstr.'
  [vsscanf]='it says nothing about a number that is too large. Take libstr.'
  [asctime]='it gives the same block to every caller. Use strftime().'
  [ctime]='it gives the same block to every caller. Use strftime().'
  [rewind]='it takes away the mark of a failed read or write, and says nothing about its own failure. Use fseek().'
  [system]='it gives a text to a shell, which can run anything in it.'
  [setjmp]='it jumps over the code that frees. Return an error.'
  [longjmp]='it jumps over the code that frees. Return an error.'
  [strdup]='C11 does not have it. Use strlen(), an allocation and memcpy().'
  [strndup]='C11 does not have it. Use an allocation and memcpy().'
  [random]='C11 does not have it. Take libprng.'
  [srandom]='C11 does not have it. Take libprng.'
  [access]='C11 does not have it. Open the file, and see whether that works.'
  [signal]='it changes what a signal does in the whole program. That is the decision of the program.'
  [raise]='it sends a signal to the whole program. Return an error.'
  [alloca]='a size that is too large overwrites the stack, and the call cannot say so. Take liballocator.'
);
# What ends the program: for main() only.
ENDING_FUNCTIONS='exit abort _Exit quick_exit assert';
# How a function is called in C, the variable in the name of a section, such as
# .data.rel.ro.local.table.0, and a folder that the next step leaves again.
NAME_PATTERN='^[A-Za-z_]';
VARIABLE_PATTERN='([A-Za-z_][A-Za-z_0-9]*)(\.[0-9]+)?$';
STEP_BACK_PATTERN='^(.*/)?[^/.][^/]*/\.\./(.*)$';
# What a function whose name ends in _print may call: it writes for the user.
PRINTING_FUNCTIONS="${JOB_FUNCTIONS[MESSAGE_CALLS]} fwrite fputs fputc putc";

# A file of the library, and a file that is checked at all.
LIBRARY_PATH_PATTERN='^(src|include)/';
CHECKED_PATH_PATTERN='^(src|include|tests)/';
# Another name that the C library gives to a function, such as __isoc99_sscanf, and
# the function that assert() calls.
OTHER_NAME_PATTERN='^(__isoc[0-9]+_|__sysv_|_)(.+)$';
ASSERT_NAME='__assert_fail';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/tokens.sh" || exit 1;

# Function to write down the job of each function: JOB_OF[malloc]=MEMORY_CALLS.
# One that no job allows is "banned", and one for main() only is "ending".
#
# Usage:
#   list_jobs;
list_jobs() {
  local job='';
  local name='';
  declare -gA JOB_OF=();
  for name in "${!BANNED_FUNCTIONS[@]}"; do
    JOB_OF[$name]='banned';
  done;
  for name in $ENDING_FUNCTIONS; do
    JOB_OF[$name]='ending';
  done;
  for job in "${!JOB_FUNCTIONS[@]}"; do
    for name in ${JOB_FUNCTIONS[$job]}; do
      JOB_OF[$name]=$job;
    done;
  done;
}

# Function to judge a call. It sets PROBLEM to what is wrong with it, or to
# nothing.
#
# Arguments:
#   $1 - The function that is called.
#   $2 - The function that calls it; empty outside a function.
#   $3 - The file.
#
# Usage:
#   judge_call malloc csv_open src/reader.c;
judge_call() {
  local name=$1;
  local caller=$2;
  local file=$3;
  local job=${JOB_OF[$name]:-};
  PROBLEM='';
  if [ "$job" = 'banned' ]; then
    PROBLEM="leave $name() out: ${BANNED_FUNCTIONS[$name]}";
    return;
  fi;
  if [ "$job" = 'ending' ]; then
    if [ "$caller" != 'main' ]; then
      PROBLEM="only main() may call $name(). Return an error.";
    fi;
    return;
  fi;

  # The rest is free for the tests, and for a library with the job.
  if [[ -z "$job" || ! "$file" =~ $LIBRARY_PATH_PATTERN || " $LIBRARY_JOBS " == *" $job "* ]]; then
    return;
  fi;
  if [[ "$caller" == *_print && " $PRINTING_FUNCTIONS " == *" $name "* ]]; then
    return;
  fi;
  PROBLEM="$name() has one place: ${JOB_ADVICE[$job]}. If this library is that place, write the reason into $job, in library.conf.";
}

# Function to find the risky calls in the source of a file, and to print them.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_source src/reader.c;
check_source() {
  local file=$1;
  local index=0;
  local text='';
  local depth=0;
  local parenthesis_depth=0;
  local name='';
  local previous='';
  local before='';
  local caller='';
  read_tokens "$file" || return 1;
  for index in "${!TOKEN_KINDS[@]}"; do
    text=${TOKEN_TEXTS[index]};
    case "${TOKEN_KINDS[index]}" in
      comment | directive) continue ;;
      string | character) text='"' ;;
    esac;
    if [[ "$text" == '(' && "$depth" -eq 0 ]]; then
      # The name of a function that begins. A parameter can have parentheses too.
      if [ "$parenthesis_depth" -eq 0 ]; then
        name=$previous;
      fi;
      parenthesis_depth=$((parenthesis_depth + 1));
    elif [[ "$text" == ')' && "$depth" -eq 0 ]]; then
      parenthesis_depth=$((parenthesis_depth - 1));
    elif [[ "$text" == '(' && "$previous" =~ $NAME_PATTERN && "$before" != '.' && "$before" != '->' ]]; then
      judge_call "$previous" "$caller" "$file";
      if [ -n "$PROBLEM" ]; then
        echo "$file:${TOKEN_LINES[index]}: $PROBLEM";
      fi;
    elif [ "$text" = '{' ]; then
      if [ "$depth" -eq 0 ]; then
        caller=$name;
      fi;
      depth=$((depth + 1));
    elif [ "$text" = '}' ]; then
      depth=$((depth - 1));
    fi;
    before=$previous;
    previous=$text;
  done;
}

# Function to find the file and the line of a reference. It sets PLACE to them,
# from the library's folder, such as src/reader.c:12. For a file that isn't the
# library's own, it is empty.
#
# Arguments:
#   $1 - The object.
#   $2 - The section, such as .text.csv_open.
#   $3 - The place in it.
#
# Usage:
#   find_place build/calls/reader.o .text.csv_open 24;
find_place() {
  local object=$1;
  local section=$2;
  local offset=$3;
  PLACE=$(addr2line -e "$object" -j "$section" "0x$offset") || return 1;
  # Some places have a note behind them, such as "(discriminator 3)".
  PLACE=${PLACE%% (*};
  while [[ "$PLACE" =~ $STEP_BACK_PATTERN ]]; do
    PLACE=${BASH_REMATCH[1]}${BASH_REMATCH[2]};
  done;
  PLACE=${PLACE#"$PWD"/};
  if [[ ! "$PLACE" =~ $CHECKED_PATH_PATTERN ]]; then
    PLACE='';
  fi;
}

# Function to find the risky functions in what the compiler made of a source,
# and to print them.
#
# Arguments:
#   $1 - The source.
#
# Usage:
#   check_compiled src/reader.c;
check_compiled() {
  local source_file=$1;
  local object="$OBJECTS_PATH/${source_file%.c}.o";
  local file=$source_file;
  local first_line='';
  local references='';
  local offset='';
  local number='';
  local type='';
  local value='';
  local name='';
  local rest='';
  local section='';
  local section_file='';
  local caller='';
  # The source that check_headers() made for a header only names the header.
  IFS= read -r first_line < "$source_file";
  if [[ "$first_line" == "#include \"$PWD/"* ]]; then
    file=${first_line#"#include \"$PWD/"};
    file=${file%\"};
  fi;
  references=$(readelf --relocs --wide "$object") || return 1;
  while read -r offset number type value name rest; do
    # Relocation section '.rela.text.csv_open' at offset 0x1628 contains 2 entries:
    if [ "$offset" = 'Relocation' ]; then
      section=${type#\'.rela};
      section=${section%\'};
      section_file='src/';
      continue;
    fi;
    if [ "$name" = "$ASSERT_NAME" ]; then
      name='assert';
    elif [[ "$name" =~ $OTHER_NAME_PATTERN && -z "${JOB_OF[$name]:-}" ]]; then
      name=${BASH_REMATCH[2]};
    fi;
    if [[ -z "$name" || -z "${JOB_OF[$name]:-}" ]]; then
      continue;
    fi;

    # To look up a place takes time, so only a call that is wrong gets one. A
    # function stands in one file, which its first place tells; before that, it is
    # judged like the library's own. A variable that holds the risky function has a
    # name, and no line. Inside a function, a number follows its name.
    caller='';
    if [[ "$section" == .text.* ]]; then
      caller=${section#.text.};
      judge_call "$name" "$caller" "$section_file";
      if [ -z "$PROBLEM" ]; then
        continue;
      fi;
      find_place "$object" "$section" "$offset" || return 1;
      section_file=$PLACE;
    else
      [[ "$section" =~ $VARIABLE_PATTERN ]];
      PLACE="$file, in ${BASH_REMATCH[1]:-a variable}";
    fi;
    judge_call "$name" "$caller" "$PLACE";
    if [[ -n "$PROBLEM" && -n "$PLACE" ]]; then
      echo "$PLACE: $PROBLEM";
    fi;
  done <<< "$references";
}

LOOK=$1;
LIBRARY_JOBS=$2;
shift 2;
list_jobs;
if [ "$LOOK" = 'source' ]; then
  check_side_by_side check_source "$@";
elif [ "$LOOK" = 'compiled' ]; then
  OBJECTS_PATH=$1;
  shift 1;
  check_side_by_side check_compiled "$@";
else
  fail "calls.sh looks at the source or at what is compiled, and not at \"$LOOK\".";
fi;

# Several sources can include one header: name its places once.
problems=$(print_results);
if [ -n "$problems" ]; then
  sort -u <<< "$problems" | sort -s -t : -k 1,1 -k 2,2n;
  exit 1;
fi;
