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

# @file helper.sh
# @brief The functions run.sh is made of.
#
# Each function works on the library in $PROJECT_PATH, whose settings
# read_settings() has read, and ends the script with a message when a step
# fails. run.sh sets $SCRIPTS_PATH, $JOB and $MARCH, the CPU to build for.
#
# @usage
#   source helper.sh;

# What runs the README's examples and compares their output.
source "$SCRIPTS_PATH/example_output.sh" || exit 1;

# The flags every compile uses. Without -fno-semantic-interposition, gcc calls each function
# of the library that isn't static through a table, because a program could replace it.
BASE_FLAGS=(-O3 -march="$MARCH" -ffp-contract=off -fno-semantic-interposition -g -fpic -save-temps);
STRICT_FLAGS=(-Wall -Werror -pedantic-errors);
# The warnings on top, unless library.conf turns them off.
FAMILY_WARNING_FLAGS=(
  -Wextra -Werror=return-mismatch -Werror=int-conversion
  -Werror=implicit-function-declaration -Werror=incompatible-pointer-types
  -Wconversion -Wdouble-promotion -Wformat=2 -Wformat-overflow=2
  -Wformat-truncation=2 -Wwrite-strings -Wcast-qual -Wmissing-prototypes
  -Wmissing-declarations -Wstrict-prototypes -Wold-style-definition -Wshadow
  -Wnull-dereference -Wcast-align=strict -Wpointer-arith -Wundef -Wvla
  -Walloca -Wredundant-decls -Wjump-misses-init -Wlogical-op
  -Wduplicated-cond -Wduplicated-branches -Winit-self -Warray-bounds=2
  -Wshift-overflow=2 -Wstringop-overflow=4 -Wbad-function-cast
  -Wnested-externs -Wswitch-enum -Wswitch-default -Wformat-signedness
  -Wmissing-variable-declarations -Wstrict-aliasing=2 -Wunused-macros
  -Wtrampolines
);
# A 0 in the place of NULL. Before version 15, gcc knows this one only for C++, and
# with -Werror it refuses to compile C with it.
NULL_FLAG='-Wzero-as-null-pointer-constant';
# What the files of bin/ get, which a release has too, against a mistake that somebody
# uses for an attack. Ubuntu's gcc adds most of it by itself, and another gcc doesn't.
# - _FORTIFY_SOURCE: a memcpy() or a snprintf() that writes past a block whose size
#   gcc knows ends the program.
# - stack-protector: so does a write past an array on the stack, when the function
#   ends.
# - stack-clash: a large array can't jump over the end of the stack.
# - relro and now: the table with the addresses of the other libraries' functions is
#   filled when the program starts, and nothing can write to it afterwards.
HARDENING_FLAGS=(-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=3 -fstack-protector-strong -fstack-clash-protection);
HARDENING_LINK_FLAGS=(-Wl,-z,relro -Wl,-z,now);
# What links a shared library, also that of a pin.
# - Bsymbolic-functions: a call from one file of the library to another is a direct one.
#   The functions of other libraries, such as malloc(), still come from the program first.
# - version-script: what has _internal_ in its name isn't exported.
# - as-needed: the library loads only the libraries that it uses. Ubuntu's gcc does this by
#   itself, and another one doesn't.
# - $ORIGIN: the library looks for the ones that it needs in its own folder. So a program names only
#   the library that it calls. LD_LIBRARY_PATH comes first.
SHARED_LINK_FLAGS=(-Wl,-Bsymbolic-functions -Wl,--version-script="$SCRIPTS_PATH/exports.txt" -Wl,--as-needed -Wl,-rpath,'$ORIGIN');
# How many bytes a function of src/ may put on the stack: it takes them from the
# program that uses the library. A test may use more.
STACK_FLAG='-Wstack-usage=8192';
# "undefined" doesn't look at a double that is too large for an int.
# Some systems let gcc turn memcpy() into a __memcpy_chk(), which the sanitizers
# don't look at. -U_FORTIFY_SOURCE leaves it a memcpy().
SANITIZER_FLAGS=(-U_FORTIFY_SOURCE -fsanitize=address,undefined,float-cast-overflow -fno-sanitize-recover=all);
# Fill a new block to its end, and not only its first 4,096 bytes, with a byte that
# isn't 0. Otherwise a value that nobody set often looks like a 0. stdbuf stands in front of
# gcc's part in the list of the loaded libraries, and has none of its functions.
SANITIZER_OPTIONS='max_malloc_fill_size=100000000:verify_asan_link_order=0';
# clang's check sees an address that is made from NULL, such as &items[3], and gcc's doesn't.
# The program stops at the mistake and says nothing, so it needs no library of clang's. The
# warnings are left to gcc.
CLANG_FLAGS=(-w -gdwarf-4 -U_FORTIFY_SOURCE -fsanitize=undefined -fsanitize-trap=undefined);
# It looks for two threads that use the same memory at once without a lock. It can't be in
# one program with the sanitizers above, so it has a job of its own.
THREAD_SANITIZER_FLAGS=(-U_FORTIFY_SOURCE -fsanitize=thread);
# A request for more memory than there is gets NULL, as from the C library. Without this, the
# sanitizer ends the program.
THREAD_SANITIZER_OPTIONS='allocator_may_return_null=1';
# The functions of other libraries that start threads: libtest's and libparallel's.
THREAD_STARTERS='unit_test_run_threads parallel_run';
# The functions of <threads.h> and the lock of a stream, and those that need none of
# thread_functions.c: they start no thread, and no other one waits for them.
THREAD_FUNCTION_PATTERN='^((thrd|mtx|cnd|tss)_[a-z]+|call_once|f(un|try)?lockfile)$';
PLAIN_THREAD_FUNCTIONS='thrd_current thrd_equal thrd_sleep thrd_yield';
# gcc is silent about a line with a macro of a system header, and NULL is one: a
# leak on a path that ends in "return NULL;" stays hidden without
# -Wsystem-headers. Where the analyzer gives up on a function, the log says so,
# and that is no error. The warnings above are left to the other checks: here
# they would find some in the system's headers, and false ones at -O0. Ubuntu's
# gcc turns -Wformat on by itself.
ANALYZER_FLAGS=(
  -fanalyzer -Werror -Wsystem-headers -Wno-format -Wanalyzer-too-complex
  -Wno-error=analyzer-too-complex
);
# Without optimization each line keeps its own count. A function that no test
# calls must count too, and gcc leaves out an inline one unless it is told to
# keep it. The other checks look at the warnings: without optimization gcc gives
# false ones.
COVERAGE_FLAGS=(-O0 --coverage -fkeep-inline-functions -fprofile-update=atomic -w);
# Each call keeps its name, and each function and each variable has a section of
# its own. The warnings are left to the other compiles.
CALL_FLAGS=(
  -O0 -fno-builtin -ffunction-sections -fdata-sections -fkeep-inline-functions
  -fkeep-static-functions -w
);
VALGRIND_FLAGS=(--error-exitcode=1 --leak-check=full --errors-for-leak-kinds=definite,indirect --track-origins=yes);
COMPILER=${CC:-gcc};
JOB_SOURCES=();   # What a job adds to each program of the tests.
MEMORY_LIMIT=${MEMORY_LIMIT:-12};   # The memory a program of the tests may take, in GB.
TEST_SECONDS=${TEST_SECONDS:-600};  # The time a program of the tests may take.
KILL_SECONDS=10;           # What a program that is stopped has left to end by itself.
STOPPED_CODE=124;          # The exit code of a program that was stopped, and then of the job.
TEST_FILE_SIZE=2097152;    # How many KB a program of the tests may print, or write into a file.
SHOWN_SIZE=10485760;       # How many bytes of its output the job shows: the last ones.
SHOWN_LINES=100;           # How many of its failed checks the job shows, and how many of its last lines.
SHOWN_WIDTH=1000;          # How much of the line of a failed check the job shows.
FAILED_PATTERN='^(\[Failed\]|FAIL:)';   # How the line of a check that failed begins.
FINDING_COUNT=0;           # How many checks found something so far (see note_finding()).

# Where the pins are cloned from; the self-test clones from a local folder.
PINS_URL=${PINS_URL:-https://github.com/adrian-tech-enthusiast};
# The warnings a README's example is compiled with: those a careful user has.
EXAMPLE_FLAGS=(-Wall -Wextra -Werror -pedantic-errors);
# The lines around a C block of the README.
CODE_FENCE_PATTERN='^[[:blank:]]*```[cC][[:blank:]]*$';
FENCE_END_PATTERN='^[[:blank:]]*```[[:blank:]]*$';
# A block with a main() is an example, and the others are parts of a program.
MAIN_PATTERN='^[[:space:]]*int[[:space:]]+main[[:space:]]*\(';
# The command of the README that links a program with the library.
LINK_COMMAND_PATTERN='^[[:blank:]]*gcc[[:blank:]].*my_program\.c([[:blank:]]|$)';
MIN_REASON_LENGTH=10;   # The letters of a reason. "yes" is none.
# An entry of INT_RESULTS, INT_COUNTS or STATUS_WITHOUT_OK: the name, and the reason.
INT_REASON_PATTERN='^([a-z][A-Za-z0-9_.]*): ([^;]+)$';
# What STATUS_HEADER holds: a header of include/, without the folder.
STATUS_HEADER_PATTERN='^[a-z][a-z0-9_]*_status_codes\.h$';
# What TEST_LIBRARY holds: files of include/ and src/, where a * stands for any letters.
FILE_LIST_PATTERN='^[a-z0-9_*]+\.[ch]( [a-z0-9_*]+\.[ch])*$';
# The line of CITATION.cff with the version of the next release. It gives its first number, and
# the next one the whole version.
CITED_VERSION='s/^version: ([0-9]+)\.[0-9]+\.[0-9]+$/\1/p';
WHOLE_CITED_VERSION='s/^version: ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p';
# What a shared library is called. Pins that an earlier version of these scripts built have
# another name inside, so they are built again.
SHARED_NAME_FORM='lib<name>.so.<main version>';
# A line of deps.txt that asks for the branch next of a library.
NEXT_PIN_PATTERN='^[[:blank:]]*[^#[:blank:]][^[:blank:]]*[[:blank:]]+next([[:blank:]]|$)';
# The tag of a release: its main version, and the two numbers behind it. None begins with a 0
# that has a digit behind it, which would be an octal number for the shell.
RELEASE_PATTERN='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$';
CLONE_PAUSES=(5 20 60);   # The seconds before each further try of a clone: GitHub can refuse many jobs that start together.
EXAMPLE_SECONDS=${EXAMPLE_SECONDS:-60};         # The time one example of the README may take.

# The settings of library.conf, with their defaults.
NAME='';                   # The library's name, such as libjson.
LINK='';                   # What the library and its tests link, such as -lstr -lm.
TEST_LINK='';              # What only the tests link, such as -lprng.
TEST_WRAPS='';             # The functions the tests replace, such as malloc.
TEST_DEFINES='';           # The macros the tests are built with.
TEST_LIBRARY='';           # The files of the second library, which only tests need.
TEST_LANGUAGES='';         # The languages the tests set, such as es_ES.
OUTPUT_TESTS='';           # The programs whose output is compared with a file.
THREADS='no';              # "yes" when the library or its tests start threads.
STRICT_WARNINGS='yes';     # "no" leaves the warnings on top out.
C_STANDARD='c11';          # The C standard to compile with.
ANALYZER_LEVEL='-O0 -O3';  # The optimizations the static analyzer runs at.
SKIPPED_CHECKS='';         # The checks a library does not pass yet.
CHECKS_OFF='';             # What the job linters leaves out, such as misc-no-recursion.
INT_RESULTS='';            # The public functions that may return an int, each with the reason.
INT_COUNTS='';             # The parameters and fields that may count in an int, each with the reason.
QUERY_EXCEPTIONS='';       # Both, as queries.sh wants them.
FAILING_EXAMPLES='';       # The README's examples that end with an error, such as 2.
SPECIAL_EXAMPLES='';       # The ones that read a file, or print something else than the README shows.
FUNCTION_PREFIXES='';      # What each public name starts with, such as vector matrix; empty for that of NAME.
ALLOWED_NAMES='';          # The names that can't follow the rule.
RULE_EXCEPTIONS='';        # The functions that break a rule on purpose; see exceptions.sh.
LONGEST_FUNCTION='50';     # The code lines that a function of src/ and include/ may have.
STATUS_HEADER='';          # The header with the enums of the statuses; without it, the name and _status_codes.h.
STATUS_WITHOUT_OK='';      # The statuses whose answers are all good ones, each with the reason.
COMPATIBLE_CHANGES='';      # What changed since the last release without breaking a program, each with its reason.
ENUMS_WITHOUT_OK='';       # Their names, as statements.sh wants them.
COMPATIBLE_NAMES='';       # The names of COMPATIBLE_CHANGES.
HEADER_WITHOUT_THREADS=''; # Why the main header says nothing about threads; see headers.sh.
REPEATED_TEST_LINES='0';   # The lines of passed checks that are there more than once.
# The jobs whose risky functions the library may call. Each holds the reason. See
# calls.sh for the functions.
CALL_SETTINGS=(
  MEMORY_CALLS FILE_CALLS STREAM_CALLS MESSAGE_CALLS NUMBER_CALLS RANDOM_CALLS
  CLOCK_CALLS SURROUNDINGS_CALLS THREAD_CALLS
);
MEMORY_CALLS='';
FILE_CALLS='';
STREAM_CALLS='';
MESSAGE_CALLS='';
NUMBER_CALLS='';
RANDOM_CALLS='';
CLOCK_CALLS='';
SURROUNDINGS_CALLS='';
THREAD_CALLS='';

# Function to end the script with a message.
#
# Arguments:
#   $1 - What failed.
#
# Usage:
#   fail "cannot create the folder.";
fail() {
  local message=$1;
  echo "Error: $message" >&2;
  exit 1;
}

# Function to say that a check found something, and to go on, so that one run shows what each of
# the checks finds. end_after_findings() ends the job.
#
# Arguments:
#   $1 - What to do about the lines that the check printed.
#
# Usage:
#   note_finding 'the words above need the American spelling.';
note_finding() {
  local message=$1;
  echo "Error: $message" >&2;
  FINDING_COUNT=$((FINDING_COUNT + 1));
}

# Function to end the job when a check before it found something.
#
# Usage:
#   end_after_findings;
end_after_findings() {
  if [ "$FINDING_COUNT" -eq 1 ]; then
    exit 1;
  fi;
  if [ "$FINDING_COUNT" -gt 1 ]; then
    fail "$FINDING_COUNT checks found something. Each one has its own message above, behind what it found.";
  fi;
}

# Function to find the end of a shared library's name, and to set SHARED_SUFFIX to it. It holds
# the main version of the library, the first number of its version: .so.5 for libjson.so.5. A
# release has its version in its tag. Everything else has it in CITATION.cff, which names the
# version of the next release. A library without one has no version that a script can read, and
# its name ends in .so. check_release_files() refuses it.
#
# Arguments:
#   $1 - The folder of the library.
#   $2 - Its tag in deps.txt; empty for the library that is built here.
#
# Usage:
#   find_shared_suffix "$PINS_PATH/src/libstr" v2.1.0;
find_shared_suffix() {
  local library_path=$1;
  local tag=$2;
  local main_version='';
  if [[ "$tag" =~ $RELEASE_PATTERN ]]; then
    main_version=${BASH_REMATCH[1]};
  else
    main_version=$(sed -nE "$CITED_VERSION" "$library_path/CITATION.cff" 2> /dev/null);
  fi;
  SHARED_SUFFIX=".so${main_version:+.$main_version}";
}

# Function to link a shared library. Its file has the main version in its name and inside, as
# libjson.so.5. So a program that was built with another main version doesn't start with this
# one, and two main versions can stand in one folder. Beside it stands a link without the
# version, libjson.so, which the build of a program takes.
#
# Arguments:
#   $1 - The library's name.
#   $2 - The folder it goes into.
#   $3... - What the compiler gets: the flags, the objects and what they link.
#
# Usage:
#   link_shared_library libjson "$PROJECT_PATH/bin" "${SHARED_LINK_FLAGS[@]}" "${objects[@]}" -lm;
link_shared_library() {
  local library_name=$1;
  local library_path=$2;
  local shared_name="$1$SHARED_SUFFIX";
  shift 2;
  "$COMPILER" -shared "$@" -Wl,-soname,"$shared_name" -o "$library_path/$shared_name" || return 1;
  add_plain_name "$library_name" "$library_path";
}

# Function to make the link without the version beside a shared library, as libjson.so for
# libjson.so.5. A library without a version has that name itself.
#
# Arguments:
#   $1 - The library's name.
#   $2 - The folder with its file.
#
# Usage:
#   add_plain_name libjson "$install_path/lib";
add_plain_name() {
  local library_name=$1;
  local library_path=$2;
  if [ "$SHARED_SUFFIX" != '.so' ]; then
    ln -sf "$library_name$SHARED_SUFFIX" "$library_path/$library_name.so";
  fi;
}

# Function to read a library's settings into the variables above.
#
# The file holds SETTING="value" lines, comments and blank lines. It is read,
# never run as a script.
#
# Arguments:
#   $1 - Path to the library.conf file.
#
# Usage:
#   read_settings "$PROJECT_PATH/.github/library.conf";
read_settings() {
  local settings_file=$1;
  local line='';
  local setting_pattern='^([A-Z_]+)="([^"]*)"$';
  if [ ! -f "$settings_file" ]; then
    fail "there is no $settings_file.";
  fi;

  while IFS= read -r line || [ -n "$line" ]; do
    # Skip the comments and the blank lines.
    if [[ -z "$line" || "$line" == '#'* ]]; then
      continue;
    fi;
    if [[ ! "$line" =~ $setting_pattern ]]; then
      fail "library.conf: cannot read the line: $line";
    fi;
    case "${BASH_REMATCH[1]}" in
      NAME | LINK | TEST_LINK | TEST_LIBRARY | TEST_WRAPS | TEST_DEFINES | TEST_LANGUAGES | OUTPUT_TESTS | THREADS | STRICT_WARNINGS | C_STANDARD | ANALYZER_LEVEL | SKIPPED_CHECKS | CHECKS_OFF | INT_RESULTS | INT_COUNTS | FAILING_EXAMPLES | SPECIAL_EXAMPLES | FUNCTION_PREFIXES | ALLOWED_NAMES | RULE_EXCEPTIONS | LONGEST_FUNCTION | STATUS_HEADER | STATUS_WITHOUT_OK | COMPATIBLE_CHANGES | HEADER_WITHOUT_THREADS | REPEATED_TEST_LINES)
        printf -v "${BASH_REMATCH[1]}" '%s' "${BASH_REMATCH[2]}";
        ;;
      *)
        if [[ " ${CALL_SETTINGS[*]} " != *" ${BASH_REMATCH[1]} "* ]]; then
          fail "library.conf: unknown setting ${BASH_REMATCH[1]}.";
        fi;
        if [ "${#BASH_REMATCH[2]}" -lt "$MIN_REASON_LENGTH" ]; then
          fail "library.conf: ${BASH_REMATCH[1]} must hold the reason why the library calls these functions.";
        fi;
        printf -v "${BASH_REMATCH[1]}" '%s' "${BASH_REMATCH[2]}";
        ;;
    esac;
  done < "$settings_file";

  # Check the values the rest relies on.
  if [[ ! "$NAME" =~ ^lib[a-z0-9_]+$ ]]; then
    fail "library.conf: NAME must hold the library's name, such as libjson.";
  fi;
  if [ "$STRICT_WARNINGS" != 'yes' ] && [ "$STRICT_WARNINGS" != 'no' ]; then
    fail "library.conf: STRICT_WARNINGS must be \"yes\" or \"no\".";
  fi;
  if [ "$THREADS" != 'yes' ] && [ "$THREADS" != 'no' ]; then
    fail "library.conf: THREADS must be \"yes\" or \"no\".";
  fi;
  if [[ ! "$ANALYZER_LEVEL" =~ ^-O[0-3]( -O[0-3])*$ ]]; then
    fail "library.conf: ANALYZER_LEVEL must hold one or more of -O0, -O1, -O2 and -O3, such as \"-O0 -O1\".";
  fi;
  if [[ -n "$TEST_LIBRARY" && ! "$TEST_LIBRARY" =~ $FILE_LIST_PATTERN ]]; then
    fail "library.conf: TEST_LIBRARY must hold files of include/ and src/ without their folder, such as \"json_counter.h json_counter*.c\".";
  fi;
  if [[ ! "$TEST_LANGUAGES" =~ ^([a-z]{2,3}_[A-Z]{2}( [a-z]{2,3}_[A-Z]{2})*)?$ ]]; then
    fail "library.conf: TEST_LANGUAGES must hold languages with their countries, such as \"es_ES de_DE\".";
  fi;
  if [[ ! "$FAILING_EXAMPLES" =~ ^([1-9][0-9]*( [1-9][0-9]*)*)?$ ]]; then
    fail "library.conf: FAILING_EXAMPLES must hold the examples' numbers, such as \"2\" or \"1 3\".";
  fi;
  read_special_examples;
  read_int_reasons INT_RESULTS public-int;
  read_int_reasons INT_COUNTS count-int;
  if [[ ! "$FUNCTION_PREFIXES" =~ ^([a-z][a-z0-9_]*( [a-z][a-z0-9_]*)*)?$ ]]; then
    fail "library.conf: FUNCTION_PREFIXES must hold words in snake_case, such as \"vector matrix\".";
  fi;
  if [[ ! "$RULE_EXCEPTIONS" =~ ^([a-z][a-z0-9_]*( [a-z][a-z0-9_]*)*)?$ ]]; then
    fail "library.conf: RULE_EXCEPTIONS must hold names of functions, such as \"logger_log_text\".";
  fi;
  if [[ ! "$LONGEST_FUNCTION" =~ ^([1-9]|[1-4][0-9]|50)$ ]]; then
    fail "library.conf: LONGEST_FUNCTION must hold a number from 1 to 50.";
  fi;
  FUNCTION_PREFIXES=${FUNCTION_PREFIXES:-${NAME#lib}};
  STATUS_HEADER=${STATUS_HEADER:-${NAME#lib}_status_codes.h};
  if [[ ! "$STATUS_HEADER" =~ $STATUS_HEADER_PATTERN ]]; then
    fail "library.conf: STATUS_HEADER must hold the header of include/ with the library's statuses, such as \"state_machine_status_codes.h\".";
  fi;
  read_reasons STATUS_WITHOUT_OK 'csv_record_status: a record and the end are both good answers' 'has no _OK';
  ENUMS_WITHOUT_OK=${REASON_NAMES[*]};
  read_reasons COMPATIBLE_CHANGES 'csv_read: only a const is new, and every call compiles' 'breaks no program';
  COMPATIBLE_NAMES=${REASON_NAMES[*]};
  if [[ -n "$HEADER_WITHOUT_THREADS" && "${#HEADER_WITHOUT_THREADS}" -lt "$MIN_REASON_LENGTH" ]]; then
    fail "library.conf: HEADER_WITHOUT_THREADS must hold the reason why the main header says nothing about threads.";
  fi;
  if [[ ! "$REPEATED_TEST_LINES" =~ ^(0|[1-9][0-9]{0,4})$ ]]; then
    fail "library.conf: REPEATED_TEST_LINES must hold a number, such as 12.";
  fi;
}

# Function to read a setting that holds names, each with its reason. It sets REASON_NAMES to
# the names.
#
# Arguments:
#   $1 - The setting.
#   $2 - An entry that shows the form.
#   $3 - What each reason is for, as it follows the name.
#
# Usage:
#   read_reasons INT_RESULTS 'console_run: gives the exit code for main()' 'is an int';
read_reasons() {
  local setting=$1;
  local example=$2;
  local question=$3;
  local rest=${!setting};
  local entry='';
  REASON_NAMES=();
  while [ -n "$rest" ]; do
    entry=${rest%%; *};
    if [ "$entry" = "$rest" ]; then
      rest='';
    else
      rest=${rest#*; };
    fi;
    if [[ ! "$entry" =~ $INT_REASON_PATTERN ]]; then
      fail "library.conf: $setting can't have the entry \"$entry\". Write a name and its reason, such as \"$example\", and \"; \" between two of them.";
    fi;
    if [ "${#BASH_REMATCH[2]}" -lt "$MIN_REASON_LENGTH" ]; then
      fail "library.conf: $setting must hold the reason why ${BASH_REMATCH[1]} $question.";
    fi;
    REASON_NAMES+=("${BASH_REMATCH[1]}");
  done;
}

# Function to read INT_RESULTS or INT_COUNTS, and to add its names to QUERY_EXCEPTIONS.
#
# Arguments:
#   $1 - The setting.
#   $2 - The check of queries.txt that lets its names through.
#
# Usage:
#   read_int_reasons INT_RESULTS public-int;
read_int_reasons() {
  local setting=$1;
  local check=$2;
  local name='';
  read_reasons "$setting" 'console_run: gives the exit code for main()' 'is an int';
  for name in "${REASON_NAMES[@]}"; do
    QUERY_EXCEPTIONS+="$check $name"$'\n';
  done;
}

# Function to check that all workflows of a library name one commit of c-library-ci, so that the
# checks, the release and a local run use the same version. build.sh reads it from the workflow
# with the checks. An older build.sh names the commit itself, and it has to be the same one.
#
# Arguments:
#   $1 - Path to the library's .github folder.
#
# Usage:
#   check_versions "$PROJECT_PATH/.github";
check_versions() {
  local github_path=$1;
  local wanted_commit='';
  local wanted_place='.github/build.sh';
  local references='';
  local reference='';
  references=$(grep -rhoE 'c-library-ci/\.github/workflows/[a-z-]+\.yml@[^ ]+' "$github_path/workflows");
  if [ -z "$references" ]; then
    fail "no workflow in .github/workflows calls c-library-ci.";
  fi;
  wanted_commit=$(sed -n "s/^COMMIT='\([0-9a-f]*\)'.*/\1/p" "$github_path/build.sh");
  if [ -z "$wanted_commit" ]; then
    wanted_place='the workflow with the checks';
    wanted_commit=$(grep -F '/checks.yml@' <<< "$references" | head -n 1 | cut -d '@' -f 2);
  fi;
  for reference in $references; do
    if [ "${reference##*@}" != "$wanted_commit" ]; then
      fail "$wanted_place names commit $wanted_commit, but a workflow calls $reference.";
    fi;
  done;
}

# Function to check that nothing of a branch next reaches main or a release. Such a branch moves
# and has no release yet, so whoever installs the library could not get what the tests ran with.
#
# GitHub says what a run is for: GITHUB_BASE_REF has the branch that a pull request goes into, and
# GITHUB_REF the branch or the tag of every other run. On a machine of one's own, both are empty.
#
# Arguments:
#   $1 - Path to deps.txt.
#
# Usage:
#   check_next_pins "$PROJECT_PATH/.github/deps.txt";
check_next_pins() {
  local pins_file=$1;
  local goal='';
  local lines='';
  if [ "${GITHUB_BASE_REF:-}" = 'main' ]; then
    goal='this pull request goes into main';
  elif [ "${GITHUB_REF:-}" = 'refs/heads/main' ]; then
    goal='this is main';
  elif [[ "${GITHUB_REF:-}" == refs/tags/* || "$JOB" = 'attach' ]]; then
    goal='this is a release';
  fi;
  if [[ -z "$goal" || ! -f "$pins_file" ]]; then
    return 0;
  fi;
  lines=$(grep -nE "$NEXT_PIN_PATTERN" "$pins_file");
  if [ -n "$lines" ]; then
    echo "$lines" | sed 's/^/.github\/deps.txt:/' >&2;
    fail "the lines above ask for the branch next, and $goal. Name a release of each library.";
  fi;
}

# Function to clean up a folder.
#
# Arguments:
#   $1 - Path to the folder.
#
# Usage:
#   clean_folder "$PROJECT_PATH/build/valgrind";
clean_folder() {
  local folder=$1;
  rm -rf "$folder" && mkdir -p "$folder";
  if [ $? -ne 0 ]; then
    fail "cannot clean up $folder.";
  fi;
}

# Function to list the files of some folders by name, in one order on every
# machine: the order of the sources is the order of the code in the library.
#
# Arguments:
#   $1 - Name of the array that takes the paths.
#   $2 - The files' name pattern, such as '*.c'.
#   $3... - The folders; the ones that don't exist are left out.
#
# Usage:
#   list_files sources '*.c' "$PROJECT_PATH/src";
list_files() {
  local -n files_list=$1;
  local name_pattern=$2;
  local folder='';
  local folder_files=();
  shift 2;
  files_list=();
  for folder in "$@"; do
    if [ -d "$folder" ]; then
      mapfile -t folder_files < <(find "$folder" -type f -name "$name_pattern" | LC_ALL=C sort);
      files_list+=("${folder_files[@]}");
    fi;
  done;
}

# Function to tell whether a file belongs to the library that only tests need.
#
# Arguments:
#   $1 - The file.
#   $2 - What TEST_LIBRARY holds: names of files, where a * stands for any letters.
#
# Usage:
#   if is_for_tests "$PROJECT_PATH/src/json_counter.c" "$TEST_LIBRARY"; then
is_for_tests() {
  local file_name=${1##*/};
  local patterns=();
  local pattern='';
  read -r -a patterns <<< "$2";
  for pattern in "${patterns[@]}"; do
    if [[ "$file_name" == $pattern ]]; then
      return 0;
    fi;
  done;
  return 1;
}

# Function to find the public headers and the sources of a repository, those of the library
# and those of the one that only tests need. It sets OWN_HEADERS, OWN_SOURCES, TEST_HEADERS and
# TEST_SOURCES.
#
# Arguments:
#   $1 - The folder with include/ and src/.
#   $2 - What TEST_LIBRARY holds there.
#
# Usage:
#   find_library_files "$PROJECT_PATH" "$TEST_LIBRARY";
find_library_files() {
  local project_path=$1;
  local test_library=$2;
  local files=();
  local file='';
  OWN_HEADERS=();
  OWN_SOURCES=();
  TEST_HEADERS=();
  TEST_SOURCES=();
  list_files files '*.h' "$project_path/include";
  for file in "${files[@]}"; do
    if is_for_tests "$file" "$test_library"; then
      TEST_HEADERS+=("$file");
    else
      OWN_HEADERS+=("$file");
    fi;
  done;
  list_files files '*.c' "$project_path/src";
  for file in "${files[@]}"; do
    if is_for_tests "$file" "$test_library"; then
      TEST_SOURCES+=("$file");
    else
      OWN_SOURCES+=("$file");
    fi;
  done;
}

# Function to check TEST_LIBRARY: each of its names fits a file, both libraries have a source, and
# no file of the library includes one of the other library. A program would need that one then.
#
# Usage:
#   check_test_library;
check_test_library() {
  local files=();
  local file='';
  local names=();
  local name='';
  local included_file='';
  local problem_count=0;
  if [ -z "$TEST_LIBRARY" ]; then
    return 0;
  fi;
  list_files files '*.[ch]' "$PROJECT_PATH/include" "$PROJECT_PATH/src";
  read -r -a names <<< "$TEST_LIBRARY";
  for name in "${names[@]}"; do
    for file in "${files[@]}"; do
      if is_for_tests "$file" "$name"; then
        continue 2;
      fi;
    done;
    fail "library.conf: TEST_LIBRARY names $name, and neither include/ nor src/ has such a file.";
  done;
  if [[ "${#OWN_SOURCES[@]}" -eq 0 || "${#TEST_SOURCES[@]}" -eq 0 || "${#TEST_HEADERS[@]}" -eq 0 ]]; then
    fail "library.conf: TEST_LIBRARY makes a second library, so it needs a header of include/ and a source of src/, and the library keeps a source too.";
  fi;
  for file in "${files[@]}"; do
    if is_for_tests "$file" "$TEST_LIBRARY"; then
      continue;
    fi;
    while read -r included_file; do
      if is_for_tests "$included_file" "$TEST_LIBRARY"; then
        echo "${file#"$PROJECT_PATH/"}: it includes ${included_file##*/}, which TEST_LIBRARY names." >&2;
        problem_count=$((problem_count + 1));
      fi;
    done < <(sed -nE 's/^[[:blank:]]*#[[:blank:]]*include[[:blank:]]*[<"]([^>"]+)[>"].*/\1/p' "$file");
  done;
  if [ "$problem_count" -gt 0 ]; then
    fail "the files above belong to $NAME, and what they include belongs to ${NAME}_test. A program would need the library for the tests too.";
  fi;
}

# Function to run a command that asks GitHub, and to run it again after each pause of
# CLONE_PAUSES while it fails.
#
# Arguments:
#   $1    - What fails, for the log.
#   $2... - The command.
#
# Usage:
#   try_again "cannot clone libstr at v2.1.0" fetch_pin libstr refs/tags/v2.1.0 "$clone_path";
try_again() {
  local problem=$1;
  local pause='';
  local started=$SECONDS;
  shift;
  # No pause stands behind the last try.
  for pause in "${CLONE_PAUSES[@]}" ''; do
    "$@";
    if [ $? -eq 0 ]; then
      return 0;
    fi;
    if [ -n "$pause" ]; then
      echo "Warning: $problem. The next try is in $pause seconds." >&2;
      sleep "$pause";
    fi;
  done;
  fail "$problem: $((${#CLONE_PAUSES[@]} + 1)) tries in $((SECONDS - started)) seconds.";
}

# Function to set CREDENTIAL_OPTIONS, with which git may read a pinned library.
#
# The token of a private library reaches git through a credential helper, so
# it is never in a URL, a file or the log.
#
# Arguments:
#   $1 - The library's name.
#   $2 - "public" or "private".
#
# Usage:
#   set_credential_options libstr public;
set_credential_options() {
  local pin_name=$1;
  local visibility=$2;
  local token_helper='!f() { test "$1" = get || exit 0; echo username=x-access-token; echo "password=$GH_TOKEN"; }; f';
  CREDENTIAL_OPTIONS=(-c credential.helper=);
  if [ "$visibility" = 'private' ]; then
    if [ -z "${GH_TOKEN:-}" ]; then
      fail "$pin_name is private: set GH_TOKEN to a token that reads it, or DEV_PREFIX to a folder that holds the library.";
    fi;
    CREDENTIAL_OPTIONS+=(-c credential.helper="$token_helper");
  fi;
}

# Function to ask a pinned library for the newest commit of its branch next. It sets
# NEXT_COMMIT, which is empty when there is no such branch.
#
# Arguments:
#   $1 - The library's name.
#
# Usage:
#   ask_for_next libstr;
ask_for_next() {
  local pin_name=$1;
  local answer='';
  answer=$(GIT_TERMINAL_PROMPT=0 git "${CREDENTIAL_OPTIONS[@]}" ls-remote "$PINS_URL/$pin_name.git" refs/heads/next);
  if [ $? -ne 0 ]; then
    return 1;
  fi;
  NEXT_COMMIT=${answer%%[[:blank:]]*};
}

# Function to list the releases of a library, from the first one to the newest. It fills
# RELEASE_TAGS. A token in GH_TOKEN is used, because the library can be private.
#
# It returns 1 when GitHub gives no answer, or has no such library.
#
# Arguments:
#   $1 - The library's name.
#
# Usage:
#   list_releases libstr;
list_releases() {
  local library=$1;
  local visibility='public';
  local answer='';
  local tag='';
  RELEASE_TAGS=();
  if [ -n "${GH_TOKEN:-}" ]; then
    visibility='private';
  fi;
  set_credential_options "$library" "$visibility";
  answer=$(GIT_TERMINAL_PROMPT=0 git "${CREDENTIAL_OPTIONS[@]}" ls-remote --tags --refs "$PINS_URL/$library.git" 'v*' 2> /dev/null);
  if [ $? -ne 0 ]; then
    return 1;
  fi;
  while IFS= read -r tag; do
    if [[ "$tag" =~ $RELEASE_PATTERN ]]; then
      RELEASE_TAGS+=("$tag");
    fi;
  done < <(sed 's|.*refs/tags/||' <<< "$answer" | sort -V);
}

# Function to fetch one version of a pinned library into a new folder.
#
# Arguments:
#   $1 - The library's name.
#   $2 - The version: a commit, or a tag such as refs/tags/v2.1.0.
#   $3 - The folder.
#
# Usage:
#   fetch_pin libstr refs/tags/v2.1.0 "$pins_path/src/libstr";
fetch_pin() {
  local pin_name=$1;
  local version=$2;
  local clone_path=$3;
  rm -rf "$clone_path";
  git init --quiet "$clone_path" \
    && GIT_TERMINAL_PROMPT=0 git "${CREDENTIAL_OPTIONS[@]}" -C "$clone_path" fetch --quiet --depth 1 "$PINS_URL/$pin_name.git" "$version" \
    && git -C "$clone_path" checkout --quiet FETCH_HEAD;
}

# Function to build one cloned pin into the pins' folder. The library for tests that it may bring
# is built when TEST_LINK names it, and goes to the other pins that only the tests use.
#
# Arguments:
#   $1 - The library's name.
#   $2 - The tag.
#   $3 - The folder with its clone.
#   $4 - The folder whose lib/ and include/ it goes into: PINS_PATH or
#        TEST_PINS_PATH.
#   $5... - The flags the job adds, such as the sanitizers.
#
# Usage:
#   build_pin libstr v2.1.0 "$pins_path/src/libstr" "$pins_path" "${SANITIZER_FLAGS[@]}";
build_pin() {
  local pin_name=$1;
  local pin_tag=$2;
  local clone_path=$3;
  local pins_path=$4;
  local test_library='';
  shift 4;
  if [ -f "$clone_path/.github/library.conf" ]; then
    test_library=$(sed -nE 's/^TEST_LIBRARY="([^"]*)"$/\1/p' "$clone_path/.github/library.conf");
  fi;
  find_library_files "$clone_path" "$test_library";
  build_pinned_library "$pin_name" "$pin_tag" "$clone_path" "$pins_path" OWN_HEADERS OWN_SOURCES "$@";
  if [[ -n "$test_library" && " $TEST_LINK " == *" -l${pin_name#lib}_test "* ]]; then
    echo "==> pin ${pin_name}_test $pin_tag, only for the tests";
    build_pinned_library "${pin_name}_test" "$pin_tag" "$clone_path" "$TEST_PINS_PATH" TEST_HEADERS TEST_SOURCES "$@";
  fi;
}

# Function to build one library of a cloned pin. A library for the tests can use the library's
# pins too, and the library's pins none of the tests.
#
# A pin was checked when it was released, so its warnings are left out here.
# It is compiled with the standard of the library that needs it. In a plain C11
# library, a pin with a keyword or a function that only gcc has stops the build.
#
# Arguments:
#   $1 - The library's name.
#   $2 - The tag.
#   $3 - The folder with the clone.
#   $4 - The folder whose lib/ and include/ it goes into: PINS_PATH or
#        TEST_PINS_PATH.
#   $5 - The name of the array with its headers.
#   $6 - The name of the array with its sources.
#   $7... - The flags the job adds, such as the sanitizers.
#
# Usage:
#   build_pinned_library libstr v2.1.0 "$clone_path" "$PINS_PATH" OWN_HEADERS OWN_SOURCES;
build_pinned_library() {
  local pin_name=$1;
  local pin_tag=$2;
  local clone_path=$3;
  local objects_path="$3/objects/$1";
  local pins_path=$4;
  local -n pin_headers=$5;
  local -n pin_sources=$6;
  local pin_objects=();
  local earlier_pin='';
  local earlier_pins=();
  local usable_paths=("$PINS_PATH");
  local usable_path='';
  local include_flags=();
  shift 6;
  if [ "$pins_path" != "$PINS_PATH" ]; then
    usable_paths+=("$pins_path");
  fi;

  # Copy its headers. A header-only pin has nothing else.
  cp "${pin_headers[@]}" "$pins_path/include/";
  if [ $? -ne 0 ]; then
    fail "cannot copy the headers of $pin_name.";
  fi;
  if [ "${#pin_sources[@]}" -eq 0 ]; then
    return 0;
  fi;
  find_shared_suffix "$clone_path" "$pin_tag";

  # Compile its sources.
  for usable_path in "${usable_paths[@]}"; do
    include_flags+=(-I"$usable_path/include");
  done;
  mkdir -p "$objects_path" && cd "$objects_path" || exit 1;
  "$COMPILER" "${BASE_FLAGS[@]}" -std="$C_STANDARD" -w "$@" "${include_flags[@]}" -c "${pin_sources[@]}";
  if [ $? -ne 0 ]; then
    fail "$pin_name $pin_tag does not compile with -std=$C_STANDARD. When it needs something that this standard does not have, .github/deps.txt needs a newer release of it.";
  fi;

  # Link them with the pins before it. It loads only the ones that it uses.
  list_files pin_objects '*.o' "$objects_path";
  for usable_path in "${usable_paths[@]}"; do
    for earlier_pin in "$usable_path"/lib/lib*.so; do
      if [ -f "$earlier_pin" ]; then
        earlier_pins+=("$earlier_pin");
      fi;
    done;
  done;
  link_shared_library "$pin_name" "$pins_path/lib" "$@" "${SHARED_LINK_FLAGS[@]}" "${pin_objects[@]}" "${earlier_pins[@]}" -lm;
  if [ $? -ne 0 ]; then
    fail "$pin_name did not link.";
  fi;
  # For the README's commands that name the static library.
  ar rcs "$pins_path/lib/$pin_name.a" "${pin_objects[@]}";
  if [ $? -ne 0 ]; then
    fail "cannot create the static library of $pin_name.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to read deps.txt into PIN_NAMES, PIN_TAGS, PIN_VISIBILITIES and PIN_USERS, and the
# newest commit of each branch next into PIN_COMMITS. That one is empty for a tag, which never
# moves.
#
# Arguments:
#   $1 - Path to deps.txt.
#
# Usage:
#   read_pins "$PROJECT_PATH/.github/deps.txt";
read_pins() {
  local pins_file=$1;
  local pin_name='';
  local pin_tag='';
  local visibility='';
  local user='';
  local rest='';
  PIN_NAMES=();
  PIN_TAGS=();
  PIN_VISIBILITIES=();
  PIN_USERS=();
  PIN_COMMITS=();
  while read -r pin_name pin_tag visibility user rest || [ -n "$pin_name" ]; do
    if [[ -z "$pin_name" || "$pin_name" == '#'* ]]; then
      continue;
    fi;
    if [[ -n "$rest" || ("$visibility" != 'public' && "$visibility" != 'private') || ("$user" != '' && "$user" != 'tests') ]]; then
      fail "deps.txt: each line holds a library, its tag, public or private, and \"tests\" when only the tests use it: $pin_name $pin_tag $visibility $user $rest";
    fi;
    NEXT_COMMIT='';
    if [ "$pin_tag" = 'next' ]; then
      set_credential_options "$pin_name" "$visibility";
      try_again "cannot ask $pin_name for its branch next" ask_for_next "$pin_name" < /dev/null;
      if [ -z "$NEXT_COMMIT" ]; then
        fail "$pin_name has no branch next, and .github/deps.txt asks for it: name a release.";
      fi;
    fi;
    PIN_NAMES+=("$pin_name");
    PIN_TAGS+=("$pin_tag");
    PIN_VISIBILITIES+=("$visibility");
    PIN_USERS+=("$user");
    PIN_COMMITS+=("$NEXT_COMMIT");
  done < "$pins_file";
}

# Function to compare the pins of one fetched pin with the pins of the library, and to stop at the
# first one that doesn't fit.
#
# A pin was built and tested with the releases that its own deps.txt names. So the library has to
# pin each of them too, with that release or a later one of the same main version. An older one
# can lack a function that the pin calls, and the compiler would name neither of them.
#
# A line that the pin has for its tests doesn't count. Only releases are compared: the branch next
# has no version, in the pin's file and in the library's.
#
# Arguments:
#   $1 - The pin's name.
#   $2 - The pin's tag.
#   $3 - Path to the deps.txt of the pin.
#
# Usage:
#   check_pins_of_pin liballocator v3.3.1 "$PINS_PATH/src/liballocator/.github/deps.txt";
check_pins_of_pin() {
  local pin_name=$1;
  local pin_tag=$2;
  local needs_file=$3;
  local needed_name='';
  local needed_tag='';
  local user='';
  local needed=();
  local own=();
  local own_tag='';
  local number=0;
  local need='';
  while read -r needed_name needed_tag _ user _ || [ -n "$needed_name" ]; do
    # An empty line has no release either.
    if [[ "$needed_name" == '#'* || "$user" = 'tests' || ! "$needed_tag" =~ $RELEASE_PATTERN ]]; then
      continue;
    fi;
    needed=("${BASH_REMATCH[@]:1}");
    need="deps.txt: $pin_name $pin_tag needs $needed_name $needed_tag";
    own_tag='';
    for number in "${!PIN_NAMES[@]}"; do
      if [ "${PIN_NAMES[number]}" = "$needed_name" ]; then
        own_tag=${PIN_TAGS[number]};
      fi;
    done;
    if [ -z "$own_tag" ]; then
      fail "$need or later, and this library pins no $needed_name.";
    fi;
    if [[ ! "$own_tag" =~ $RELEASE_PATTERN ]]; then
      continue;
    fi;
    own=("${BASH_REMATCH[@]:1}");
    if [ "${own[0]}" -ne "${needed[0]}" ]; then
      fail "$need or a later release of version ${needed[0]}, and this library pins $needed_name $own_tag.";
    fi;
    if [[ "${own[1]}" -lt "${needed[1]}" || ("${own[1]}" -eq "${needed[1]}" && "${own[2]}" -lt "${needed[2]}") ]]; then
      fail "$need or later, and this library pins $needed_name $own_tag.";
    fi;
  done < "$needs_file";
}

# Function to make the pinned libraries ready. It sets PINS_PATH to the folder
# with their lib/ and include/, and TEST_PINS_PATH to the one of the libraries
# that only the tests use. Only the compiling of the tests gets the second one, so
# the compiler finds none of its headers for the library.
#
# The pins are built once for each job, and again when a pin, the flags or
# the compiler changes.
#
# Arguments:
#   $1... - The flags the job adds to every compile.
#
# Usage:
#   prepare_pins "${SANITIZER_FLAGS[@]}";
prepare_pins() {
  local pins_file="$PROJECT_PATH/.github/deps.txt";
  local compiler_version='';
  local pins_text='';
  local wanted_state='';
  local built_state='';
  local number=0;
  local pin_name='';
  local pin_tag='';
  local commit='';
  local pin_path='';
  local pins_job='';
  PINS_PATH='';
  TEST_PINS_PATH='';
  if [ ! -f "$pins_file" ]; then
    return 0;
  fi;
  if [ -n "${DEV_PREFIX:-}" ]; then
    PINS_PATH=$(readlink -f "$DEV_PREFIX");
    TEST_PINS_PATH="$PINS_PATH/tests";
    return 0;
  fi;

  # Keep the ones an earlier run built, when nothing they depend on changed. A branch moves while
  # the text of deps.txt stays the same, so its commit counts too.
  # A script of the library runs after the unit tests, and takes their pins.
  pins_job=$JOB;
  if [ "$JOB" = 'run' ]; then
    pins_job='unit-tests';
  fi;
  PINS_PATH="$PROJECT_PATH/build/deps/$pins_job";
  TEST_PINS_PATH="$PINS_PATH/tests";
  compiler_version=$("$COMPILER" --version);
  pins_text=$(cat "$pins_file");
  read_pins "$pins_file";
  wanted_state="$compiler_version ${BASE_FLAGS[*]} ${SHARED_LINK_FLAGS[*]} -std=$C_STANDARD $TEST_LINK $* $pins_text ${PIN_COMMITS[*]} $SHARED_NAME_FORM";
  if [ -f "$PINS_PATH/state.txt" ]; then
    built_state=$(cat "$PINS_PATH/state.txt");
    if [ "$built_state" = "$wanted_state" ]; then
      return 0;
    fi;
  fi;

  # Fetch every pin before one is built: a pin that is too old for another pin is named first.
  clean_folder "$PINS_PATH";
  mkdir -p "$PINS_PATH/lib" "$PINS_PATH/include" "$PINS_PATH/src" "$TEST_PINS_PATH/lib" "$TEST_PINS_PATH/include";
  for number in "${!PIN_NAMES[@]}"; do
    pin_name=${PIN_NAMES[number]};
    pin_tag=${PIN_TAGS[number]};
    commit=${PIN_COMMITS[number]};
    set_credential_options "$pin_name" "${PIN_VISIBILITIES[number]}";
    try_again "cannot clone $pin_name at $pin_tag" fetch_pin "$pin_name" "${commit:-refs/tags/$pin_tag}" "$PINS_PATH/src/$pin_name";
  done;
  for number in "${!PIN_NAMES[@]}"; do
    pin_name=${PIN_NAMES[number]};
    pin_tag=${PIN_TAGS[number]};
    if [[ "$pin_tag" != 'next' && -f "$PINS_PATH/src/$pin_name/.github/deps.txt" ]]; then
      check_pins_of_pin "$pin_name" "$pin_tag" "$PINS_PATH/src/$pin_name/.github/deps.txt";
    fi;
  done;

  # Build each pin, in the file's order.
  for number in "${!PIN_NAMES[@]}"; do
    pin_name=${PIN_NAMES[number]};
    pin_tag=${PIN_TAGS[number]};
    commit=${PIN_COMMITS[number]};
    pin_path=$PINS_PATH;
    if [ "${PIN_USERS[number]}" = 'tests' ]; then
      pin_path=$TEST_PINS_PATH;
    fi;
    echo "==> pin $pin_name $pin_tag${commit:+ (${commit:0:8})}";
    build_pin "$pin_name" "$pin_tag" "$PINS_PATH/src/$pin_name" "$pin_path" "$@";
  done;
  printf '%s\n' "$wanted_state" > "$PINS_PATH/state.txt";
}

# Function to set COMPILE_FLAGS and LINK_FLAGS for one job, and what the tests get
# on top: TEST_COMPILE_FLAGS and TEST_LINK_FLAGS.
#
# Arguments:
#   $1... - The flags the job adds to every compile.
#
# Usage:
#   prepare_flags "${SANITIZER_FLAGS[@]}";
prepare_flags() {
  prepare_pins "$@";
  # The tests must not see the token the pins needed, and not the one of the library itself.
  unset GH_TOKEN OWN_TOKEN;

  COMPILE_FLAGS=("${BASE_FLAGS[@]}" -std="$C_STANDARD");
  if [ "$JOB" = 'analyzer' ]; then
    COMPILE_FLAGS+=("${ANALYZER_FLAGS[@]}");
  else
    COMPILE_FLAGS+=("${STRICT_FLAGS[@]}");
  fi;
  if [ "$JOB" != 'analyzer' ] && [ "$STRICT_WARNINGS" = 'yes' ]; then
    COMPILE_FLAGS+=("${FAMILY_WARNING_FLAGS[@]}");
    if "$COMPILER" -Werror "$NULL_FLAG" -x c -fsyntax-only /dev/null 2> /dev/null; then
      COMPILE_FLAGS+=("$NULL_FLAG");
    fi;
  fi;
  COMPILE_FLAGS+=("$@");

  # LINK and TEST_LINK hold words that are meant to split.
  LINK_FLAGS=($LINK);
  TEST_COMPILE_FLAGS=();
  TEST_LINK_FLAGS=($TEST_LINK);
  if [ -n "$PINS_PATH" ]; then
    COMPILE_FLAGS+=(-I"$PINS_PATH/include");
    LINK_FLAGS=(-L"$PINS_PATH/lib" -Wl,-rpath-link,"$PINS_PATH/lib" "${LINK_FLAGS[@]}");
    TEST_COMPILE_FLAGS=(-I"$TEST_PINS_PATH/include");
    TEST_LINK_FLAGS=(-L"$TEST_PINS_PATH/lib" -L"$PINS_PATH/lib" -Wl,-rpath-link,"$TEST_PINS_PATH/lib" "${TEST_LINK_FLAGS[@]}");
  fi;
}

# Function to check that no two sources of one program share a name: the
# compiler names the object of each source after it, so one would silently
# replace the other.
#
# Arguments:
#   $1... - The sources.
#
# Usage:
#   check_source_names "${library_sources[@]}" "${test_sources[@]}";
check_source_names() {
  local source_file='';
  local source_name='';
  local -A seen_sources=();
  for source_file in "$@"; do
    source_name=${source_file##*/};
    if [ -n "${seen_sources[$source_name]:-}" ]; then
      fail "two source files share a name: ${seen_sources[$source_name]} and $source_file.";
    fi;
    seen_sources[$source_name]=$source_file;
  done;
}

# Function to compile sources into a folder, which gets the compiler's own files
# too.
#
# Arguments:
#   $1 - The folder.
#   $2 - The name of the array with the sources.
#   $3... - The flags on top of COMPILE_FLAGS.
#
# Usage:
#   compile_sources "$build_path/library" library_sources || fail "...";
compile_sources() {
  local objects_path=$1;
  local -n sources_to_compile=$2;
  shift 2;
  # A header-only library has none.
  if [ "${#sources_to_compile[@]}" -eq 0 ]; then
    return 0;
  fi;
  mkdir -p "$objects_path" && cd "$objects_path" || exit 1;
  "$COMPILER" "${COMPILE_FLAGS[@]}" "$@" -c "${sources_to_compile[@]}";
}

# Function to check that thread_functions.c has each function for threads that a program
# calls: the thread sanitizer sees nothing of the others. The pins call some too.
#
# Arguments:
#   $1... - The objects of the program, with the one of thread_functions.c.
#
# Usage:
#   check_thread_functions "${objects[@]}";
check_thread_functions() {
  local pins=();
  local known_functions=" $PLAIN_THREAD_FUNCTIONS ";
  local address='';
  local kind='';
  local name='';
  if [ -n "$PINS_PATH" ]; then
    # The files, and not the links beside them.
    list_files pins '*.so*' "$PINS_PATH/lib" "$TEST_PINS_PATH/lib";
  fi;
  while read -r address kind name; do
    known_functions+="$name ";
  done < <(nm --defined-only "$@");
  while read -r kind name; do
    name=${name%%@*};   # The version behind the name of a shared library's function.
    if [[ "$name" =~ $THREAD_FUNCTION_PATTERN && "$known_functions" != *" $name "* ]]; then
      fail "the program or a pinned library calls $name(), which scripts/thread_functions.c of c-library-ci doesn't have. The thread sanitizer sees nothing of this call, so add the function there.";
    fi;
  done < <(nm --undefined-only "$@"; if [ "${#pins[@]}" -gt 0 ]; then nm -D --undefined-only "${pins[@]}"; fi);
}

# Function to compile and link one test program. The job can add sources of its own, which
# are in JOB_SOURCES.
#
# The library's sources are compiled without TEST_COMPILE_FLAGS, so they can't
# include a header of a library that only the tests use.
#
# Arguments:
#   $1 - The program, without .app. Its folder gets the compiler's own files.
#   $2 - The name of the array with the library's sources.
#   $3 - The name of the array with the test's sources.
#   $4... - The flags for all of them.
#
# Usage:
#   build_test_program "$build_path/$NAME" library_sources test_sources -DSMALL;
build_test_program() {
  local program=$1;
  local library_array=$2;
  local test_array=$3;
  local objects=();
  shift 3;
  compile_sources "$program" "$library_array" "$@";
  if [ $? -ne 0 ]; then
    fail "the library did not compile for its tests.";
  fi;
  compile_sources "$program" "$test_array" "$@" "${TEST_COMPILE_FLAGS[@]}";
  if [ $? -ne 0 ]; then
    fail "the tests did not compile.";
  fi;
  compile_sources "$program" JOB_SOURCES;
  if [ $? -ne 0 ]; then
    fail "the sources of the job did not compile.";
  fi;
  list_files objects '*.o' "$program";
  if [ "$JOB" = 'thread-sanitizer' ]; then
    check_thread_functions "${objects[@]}";
  fi;
  "$COMPILER" "${COMPILE_FLAGS[@]}" "$@" -o "$program.app" "${objects[@]}" "${TEST_LINK_FLAGS[@]}" "${LINK_FLAGS[@]}";
  if [ $? -ne 0 ]; then
    fail "the tests did not link.";
  fi;
}

# Function to build the library's test programs.
#
# <name>.app holds every test. Each program of OUTPUT_TESTS is one source,
# tests/<program>_main.c, with a main() of its own.
#
# Arguments:
#   $1 - The folder the programs go into.
#   $2 - The folder for the compiler's own files.
#
# Usage:
#   build_tests "$PROJECT_PATH/bin" "$PROJECT_PATH/build/unit-tests";
build_tests() {
  local programs_path=$1;
  local build_path=$2;
  local library_sources=();
  local found_sources=();
  local test_sources=();
  local program_sources=();
  local source_file='';
  local program='';
  local test_flags=();
  local word='';
  list_files library_sources '*.c' "$PROJECT_PATH/src";
  list_files found_sources '*.c' "$PROJECT_PATH/tests";
  if [ "${#found_sources[@]}" -eq 0 ]; then
    fail "there are no tests in tests/.";
  fi;

  # The macros and the replaced functions, for the program with every test only.
  for word in $TEST_DEFINES; do
    test_flags+=(-D"$word");
  done;
  for word in $TEST_WRAPS; do
    test_flags+=(-Wl,--wrap="$word");
  done;

  # Leave the output tests' sources out of the main program.
  for source_file in "${found_sources[@]}"; do
    for program in $OUTPUT_TESTS; do
      if [ "$source_file" = "$PROJECT_PATH/tests/${program}_main.c" ]; then
        continue 2;
      fi;
    done;
    test_sources+=("$source_file");
  done;
  check_source_names "${library_sources[@]}" "${test_sources[@]}";

  build_test_program "$build_path/$NAME" library_sources test_sources "${test_flags[@]}";
  for program in $OUTPUT_TESTS; do
    program_sources=("$PROJECT_PATH/tests/${program}_main.c");
    build_test_program "$build_path/$NAME.$program" library_sources program_sources;
  done;

  # The compiler's own files stay beside a program; bin/ gets the programs.
  if [ "$programs_path" != "$build_path" ]; then
    mv "$build_path/$NAME"*.app "$programs_path/" || exit 1;
  fi;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to build the languages of TEST_LANGUAGES for the tests. Few machines
# have them, and a test that has to be left out shows no mistake.
#
# Arguments:
#   $1 - The folder of the job.
#
# Usage:
#   build_languages "$build_path";
build_languages() {
  local build_path=$1;
  local language='';
  if [ -z "$TEST_LANGUAGES" ]; then
    return 0;
  fi;
  clean_folder "$build_path/languages";
  for language in $TEST_LANGUAGES; do
    localedef -c -i "$language" -f UTF-8 "$build_path/languages/$language.utf8";
    if [ $? -ne 0 ]; then
      fail "cannot build the language $language, which library.conf names in TEST_LANGUAGES. This needs the program localedef, and the files of the package locales.";
    fi;
  done;
}

# Function to check that MEMORY_LIMIT is a number that ulimit takes, and TEST_SECONDS one
# that timeout takes. For timeout, 0 is no limit.
#
# Usage:
#   check_limits;
check_limits() {
  if [[ ! "$MEMORY_LIMIT" =~ ^[1-9][0-9]{0,4}$ ]]; then
    fail "MEMORY_LIMIT must be a whole number of GB, such as 12: \"$MEMORY_LIMIT\".";
  fi;
  if [[ ! "$TEST_SECONDS" =~ ^[1-9][0-9]{0,4}$ ]]; then
    fail "TEST_SECONDS must be a whole number of seconds, such as 600: \"$TEST_SECONDS\".";
  fi;
}

# Function to call a function that runs programs, each with a limit on its memory.
# One that never stops asking for more would otherwise take the whole machine's, and
# the system would stop other programs before it.
#
# Arguments:
#   $1... - The function and its arguments.
#
# Usage:
#   with_memory_limit run_tests "$build_path" "$build_path";
with_memory_limit() {
  local exit_code=0;
  (
    if [ "$JOB" = 'sanitizers' ]; then
      # They reserve far more than they use, so they count what is used themselves.
      # The options of the caller come last, so they win.
      export ASAN_OPTIONS="$SANITIZER_OPTIONS:hard_rss_limit_mb=$((MEMORY_LIMIT * 1024))${ASAN_OPTIONS:+:$ASAN_OPTIONS}";
    elif [ "$JOB" = 'thread-sanitizer' ]; then
      export TSAN_OPTIONS="$THREAD_SANITIZER_OPTIONS:hard_rss_limit_mb=$((MEMORY_LIMIT * 1024))${TSAN_OPTIONS:+:$TSAN_OPTIONS}";
    else
      # ulimit counts in KB. It can't raise a limit that is there already, and
      # then the lower one stays.
      ulimit -v $((MEMORY_LIMIT * 1024 * 1024)) 2> /dev/null;
    fi;
    "$@";
  );
  exit_code=$?;
  # The message on a program that was stopped has said everything.
  if [ "$exit_code" -eq "$STOPPED_CODE" ]; then
    exit "$STOPPED_CODE";
  fi;
  if [ "$exit_code" -ne 0 ]; then
    # Without memory, a program can fail in any way: name the limit each time.
    echo "It had at most $MEMORY_LIMIT GB of memory. If it ran out of it, set MEMORY_LIMIT to more." >&2;
    exit 1;
  fi;
}

# Function to run a program of the tests for TEST_SECONDS at most. What it started is
# stopped with it. It gets no input, and it writes each line at once, so that the last one
# is there when it is stopped.
#
# Arguments:
#   $1 - The file for its output. Its messages go to the file beside it: tests_errors.txt
#        for tests.txt.
#   $2... - The program, with the command that runs it in front.
#
# The exit code is the program's own, and STOPPED_CODE when it was stopped.
#
# Usage:
#   run_test_program "$build_path/tests.txt" "$build_path/$NAME.app";
run_test_program() {
  local output_file=$1;
  local start_second=$SECONDS;
  local exit_code=0;
  shift;
  (
    # A lower limit that is there already stays.
    ulimit -f "$TEST_FILE_SIZE" 2> /dev/null;
    timeout -k "$KILL_SECONDS" "$TEST_SECONDS" stdbuf -oL "$@" < /dev/null > "$output_file" 2> "${output_file%.txt}_errors.txt" &

    # timeout runs the program in a group of its own, which Ctrl-C and a signal to the job
    # don't reach. So pass them on, and end like a program that got Ctrl-C.
    trap 'kill "$!"; trap - INT; kill -INT "$BASHPID"' INT TERM;
    wait "$!";
  );
  exit_code=$?;

  # timeout ends with STOPPED_CODE. The second signal, for a program that didn't end at the
  # first one, ends timeout as well.
  if [ "$exit_code" -eq 137 ] && [ $((SECONDS - start_second)) -ge "$TEST_SECONDS" ]; then
    exit_code=$STOPPED_CODE;
  fi;
  return "$exit_code";
}

# Function to print the messages of a program of the tests.
#
# Arguments:
#   $1 - The file with its output.
#
# Usage:
#   print_test_errors "$build_path/tests.txt";
print_test_errors() {
  local output_file=$1;
  tail -c "$SHOWN_SIZE" "${output_file%.txt}_errors.txt" >&2;
}

# Function to end the job when a program of the tests was stopped, and to say where it stood.
#
# Arguments:
#   $1 - The program's exit code.
#   $2 - Its name.
#   $3 - The file with its output.
#
# Usage:
#   check_test_end "$exit_code" "$NAME.app" "$build_path/tests.txt";
check_test_end() {
  local exit_code=$1;
  local program=$2;
  local output_file=$3;
  local place='It printed nothing.';
  local last_line='';
  if [ "$exit_code" -ne "$STOPPED_CODE" ]; then
    return 0;
  fi;
  last_line=$(tail -n 1 "$output_file" | tail -c 1000 | tr -d '\0');
  if [ -n "$last_line" ]; then
    place="The last line that it printed: $last_line";
  fi;
  echo "Error: $program still ran after $TEST_SECONDS seconds, and was stopped. If it only needs longer, set TEST_SECONDS to more. $place" >&2;
  exit "$STOPPED_CODE";
}

# Function to print a run of the tests that failed: the checks that failed first, and then the last
# lines, which say how far the program came. The whole output can have 10 MB.
#
# Arguments:
#   $1 - The file with its output.
#
# Usage:
#   print_failed_run "$build_path/tests.txt";
print_failed_run() {
  local output_file=$1;
  local failed_count=0;
  failed_count=$(grep -acE "$FAILED_PATTERN" "$output_file");
  if [ "$failed_count" -gt 0 ]; then
    echo "==> the checks of the tests that failed, $failed_count in all:";
    grep -aE -m "$SHOWN_LINES" "$FAILED_PATTERN" "$output_file" | cut -c "1-$SHOWN_WIDTH";
  fi;
  echo "==> the last lines of the tests. $output_file has all of them:";
  tail -c "$SHOWN_SIZE" "$output_file" | tail -n "$SHOWN_LINES";
}

# Function to run the test programs from the library's folder.
#
# Arguments:
#   $1 - The folder with the programs.
#   $2 - The folder of the job, which has the languages, and gets the output that
#        is compared.
#   $3... - The command that runs them, such as valgrind and its options;
#           nothing to run them directly.
#
# Usage:
#   with_memory_limit run_tests "$build_path" "$build_path" valgrind "${VALGRIND_FLAGS[@]}";
run_tests() {
  local programs_path=$1;
  local output_path=$2;
  local output_file="$output_path/tests.txt";
  local program='';
  local exit_code=0;
  shift 2;
  # The languages are for the tests only, and not for the tools of the job.
  if [ -n "$TEST_LANGUAGES" ]; then
    set -- env LOCPATH="$output_path/languages" "$@";
  fi;
  if [ -n "$PINS_PATH" ]; then
    export LD_LIBRARY_PATH="$PINS_PATH/lib:$TEST_PINS_PATH/lib";
  fi;
  run_test_program "$output_file" "$@" "$programs_path/$NAME.app";
  exit_code=$?;
  if [ "$exit_code" -eq 0 ]; then
    tail -c "$SHOWN_SIZE" "$output_file";
  else
    print_failed_run "$output_file";
  fi;
  print_test_errors "$output_file";
  check_test_end "$exit_code" "$NAME.app" "$output_file";
  if [ "$exit_code" -ne 0 ]; then
    fail "the tests failed.";
  fi;
  for program in $OUTPUT_TESTS; do
    output_file="$output_path/$program.txt";
    run_test_program "$output_file" "$@" "$programs_path/$NAME.$program.app";
    exit_code=$?;
    print_test_errors "$output_file";
    check_test_end "$exit_code" "$NAME.$program.app" "$output_file";
    if [ "$exit_code" -ne 0 ]; then
      fail "the $program test failed.";
    fi;
    diff "$PROJECT_PATH/tests/expected/$program.txt" "$output_file";
    if [ $? -ne 0 ]; then
      fail "the $program test's output is not tests/expected/$program.txt.";
    fi;
  done;
  unset LD_LIBRARY_PATH;
}

# Function to print what went wrong in a run of the tests: the lines of the checks that
# failed, or the last lines when there is none.
#
# Arguments:
#   $1 - The file with its output.
#
# Usage:
#   print_failures "$build_path/run_1.txt";
print_failures() {
  local output_file=$1;
  if ! grep -aE -m 20 "$FAILED_PATTERN" "$output_file" >&2; then
    tail -n 20 "$output_file" >&2;
  fi;
}

# Function to check that each line of a passed check is there once: two checks that say
# the same tell nobody which of them failed. REPEATED_TEST_LINES says how many are there
# more often, and only goes down.
#
# Arguments:
#   $1 - The file with the output of the tests.
#
# Usage:
#   check_test_lines "$build_path/run_1.txt";
check_test_lines() {
  local output_file=$1;
  local repeated_lines=();
  local repeated_count=0;
  mapfile -t repeated_lines < <(grep -a '^\[Passed\]' "$output_file" | LC_ALL=C sort | uniq -d);
  repeated_count=${#repeated_lines[@]};
  if [ "$repeated_count" -gt "$REPEATED_TEST_LINES" ]; then
    printf '%s\n' "${repeated_lines[@]:0:20}" >&2;
    fail "the tests print $repeated_count lines more than once, and $REPEATED_TEST_LINES are allowed. The first ones stand above: give each check a line of its own, so that a failure says which case it was.";
  fi;
  if [ "$repeated_count" -lt "$REPEATED_TEST_LINES" ]; then
    fail "the tests print only $repeated_count lines more than once: set REPEATED_TEST_LINES=\"$repeated_count\" in library.conf, or leave it out for 0.";
  fi;
}

# Function to run the tests twice at the same time, in a folder that has only an empty
# build/ in it. So a test finds no file of the repository and none of an earlier run,
# and two runs that share a file or a lock get in each other's way.
#
# Arguments:
#   $1 - The folder of the job.
#
# Usage:
#   with_memory_limit run_tests_together "$build_path";
run_tests_together() {
  local build_path=$1;
  local run_path="$build_path/empty-folder";
  local number=0;
  local run_ids=();
  local exit_codes=();
  local status=0;
  clean_folder "$run_path";
  mkdir "$run_path/build" || exit 1;
  cd "$run_path" || exit 1;
  if [ -n "$TEST_LANGUAGES" ]; then
    export LOCPATH="$build_path/languages";
  fi;
  if [ -n "$PINS_PATH" ]; then
    export LD_LIBRARY_PATH="$PINS_PATH/lib:$TEST_PINS_PATH/lib";
  fi;
  for number in 1 2; do
    run_test_program "$build_path/run_$number.txt" "$PROJECT_PATH/bin/$NAME.app" &
    run_ids+=("$!");
  done;
  for number in 1 2; do
    wait "${run_ids[number - 1]}";
    exit_codes+=("$?");
  done;
  for number in 1 2; do
    if [ "${exit_codes[number - 1]}" -ne 0 ]; then
      status=1;
      print_failures "$build_path/run_$number.txt";
      tail -n 20 "$build_path/run_${number}_errors.txt" >&2;
      check_test_end "${exit_codes[number - 1]}" "$NAME.app, which ran twice at the same time in an empty folder," "$build_path/run_$number.txt";
    fi;
  done;
  if [ "$status" -ne 0 ]; then
    fail "the tests passed on their own, and failed when they ran twice at the same time in an empty folder. A test makes each file that it reads, with a name that no other run has.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
  echo "The tests passed twice at the same time, in an empty folder.";
}

# Function to check that each header compiles on its own: a program may
# include it first. The ones of the tests are compiled in tests/, with the headers
# of the libraries that only the tests use. A header of the library for tests gets these too.
#
# Arguments:
#   $1 - The folder for the compiler's own files.
#
# Usage:
#   check_headers "$PROJECT_PATH/build/unit-tests/headers";
check_headers() {
  local build_path=$1;
  local headers=();
  local header='';
  local header_number=0;
  local header_source='';
  local library_sources=();
  local test_library_sources=();
  local test_sources=();
  clean_folder "$build_path";
  mkdir "$build_path/tests" || exit 1;
  list_files headers '*.h' "$PROJECT_PATH/include" "$PROJECT_PATH/src" "$PROJECT_PATH/tests";
  if [ ! -d "$PROJECT_PATH/include" ]; then
    fail "there is no include/ folder.";
  fi;
  for header in "${headers[@]}"; do
    header_number=$((header_number + 1));
    if [[ "$header" == "$PROJECT_PATH/tests/"* ]]; then
      header_source="$build_path/tests/header_$header_number.c";
      test_sources+=("$header_source");
    elif is_for_tests "$header" "$TEST_LIBRARY"; then
      header_source="$build_path/header_$header_number.c";
      test_library_sources+=("$header_source");
    else
      header_source="$build_path/header_$header_number.c";
      library_sources+=("$header_source");
    fi;
    printf '#include "%s"\n' "$header" > "$header_source";
  done;
  compile_sources "$build_path" library_sources && compile_sources "$build_path" test_library_sources "${TEST_COMPILE_FLAGS[@]}" \
    && compile_sources "$build_path/tests" test_sources "${TEST_COMPILE_FLAGS[@]}";
  if [ $? -ne 0 ]; then
    fail "a header does not compile on its own.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to list the jobs of the library that library.conf names, such as FILE_CALLS: each one
# allows the calls that belong to it. The calling function has the array.
#
# Arguments:
#   $1 - The name of the array.
#
# Usage:
#   list_jobs jobs;
list_jobs() {
  local -n jobs_list=$1;
  local setting='';
  for setting in "${CALL_SETTINGS[@]}"; do
    if [ -n "${!setting}" ]; then
      jobs_list+=("$setting");
    fi;
  done;
}

# Function to check that the source calls no risky function outside the one place for it
# (see calls.sh). It goes on after a finding.
#
# Usage:
#   check_source_calls;
#   end_after_findings;
check_source_calls() {
  local jobs=();
  local code_files=();
  list_jobs jobs;
  list_files code_files '*.[ch]' "$PROJECT_PATH/include" "$PROJECT_PATH/src" "$PROJECT_PATH/tests";
  "$SCRIPTS_PATH/calls.sh" source "${jobs[*]}" "${code_files[@]#"$PROJECT_PATH/"}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the calls above are risky. README.md of c-library-ci lists the functions, and says where each one belongs.";
  fi;
}

# Function to check the same in the compiled files, which are made for this: a macro or a pointer
# can hide a call from check_source_calls(). The headers have been compiled alone before.
#
# Arguments:
#   $1 - The folder for the compiled files.
#   $2 - The folder of check_headers().
#
# Usage:
#   check_compiled_calls "$build_path/calls" "$build_path/headers";
check_compiled_calls() {
  local build_path=$1;
  local headers_path=$2;
  local jobs=();
  local sources=();
  local source_file='';
  local object='';
  local test_flags=();
  local extra_flags=();
  local word='';
  list_jobs jobs;

  # Without -fno-builtin gcc turns a printf() into a puts(). The functions of a
  # header are compiled too when nobody calls them. Two files can have one name, so
  # each object goes into the folder of its source.
  for word in $TEST_DEFINES; do
    test_flags+=(-D"$word");
  done;
  list_files sources '*.c' "$PROJECT_PATH/src" "$PROJECT_PATH/tests" "$headers_path";
  clean_folder "$build_path";
  for source_file in "${sources[@]}"; do
    extra_flags=();
    if [[ "$source_file" == "$PROJECT_PATH/tests/"* ]]; then
      extra_flags=("${test_flags[@]}" "${TEST_COMPILE_FLAGS[@]}");
    elif [[ "$source_file" == "$headers_path/tests/"* || (-n "$TEST_LIBRARY" && "$source_file" == "$headers_path/"*) ]]; then
      extra_flags=("${TEST_COMPILE_FLAGS[@]}");
    fi;
    object="$build_path/${source_file#"$PROJECT_PATH/"}";
    mkdir -p "${object%/*}";
    "$COMPILER" "${COMPILE_FLAGS[@]}" "${extra_flags[@]}" "${CALL_FLAGS[@]}" -c -o "${object%.c}.o" "$source_file";
    if [ $? -ne 0 ]; then
      fail "$source_file did not compile for the check of the calls.";
    fi;
  done;
  "$SCRIPTS_PATH/calls.sh" compiled "${jobs[*]}" "$build_path" "${sources[@]#"$PROJECT_PATH/"}" >&2;
  if [ $? -ne 0 ]; then
    fail "the calls above are risky, and the source hides them behind a macro or a pointer. README.md of c-library-ci lists the functions, and says where each one belongs.";
  fi;
}

# Function to check that a shared library has full RELRO: LINK in library.conf comes
# after the job's own flags, and can undo them. No setting reaches the flags of the
# compiler.
#
# Arguments:
#   $1 - The shared library.
#
# Usage:
#   check_relro "$PROJECT_PATH/bin/$NAME.so";
check_relro() {
  local library_file=$1;
  local headers='';
  headers=$(readelf --segments --dynamic --wide "$library_file");
  if [ $? -ne 0 ] || [[ "$headers" != *GNU_RELRO* || "$headers" != *BIND_NOW* ]]; then
    fail "${library_file##*/} has no full RELRO: LINK in library.conf undoes ${HARDENING_LINK_FLAGS[*]}.";
  fi;
}

# Function to check that a program sees only the public functions of a shared library, which
# are the ones that one of its headers declares. A program can have any other name for
# something of its own. When the library has a variable with that name, both use the one of the
# program from then on, and the linker says nothing.
#
# Arguments:
#   $1 - The shared library.
#   $2... - Its headers of include/.
#
# Usage:
#   check_visible_names "$PROJECT_PATH/bin/$NAME.so" "${OWN_HEADERS[@]}";
check_visible_names() {
  local library_file=$1;
  local library_name=${1##*/};
  local declarations='';
  local declared_name='';
  local visible_names='';
  local name='';
  local rest='';
  local undeclared_count=0;
  local -A is_public=();
  shift 1;
  # The comments are left out: they can name a function that the header doesn't declare.
  declarations=$("$COMPILER" -fpreprocessed -E -P -w -x c /dev/null "$@");
  if [ $? -ne 0 ]; then
    fail "cannot read the headers of include/.";
  fi;
  # A function's name stands before a parenthesis, and a variable's one at the end of an extern line.
  while read -r declared_name; do
    is_public[$declared_name]=1;
  done < <(
    grep -oE '[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(' <<< "$declarations" | tr -d '([:blank:]';
    sed -nE 's/^[[:space:]]*extern[[:space:]].*[^A-Za-z0-9_]([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*(\[[^]]*\])*;.*/\1/p' <<< "$declarations";
  );
  visible_names=$(nm --dynamic --defined-only --format=posix "$library_file");
  if [ $? -ne 0 ]; then
    fail "cannot read the names of $library_name.";
  fi;
  while read -r name rest; do
    # The names that begin with an underscore are the linker's own.
    if [[ -n "$name" && "$name" != _* && -z "${is_public[$name]:-}" ]]; then
      echo "$library_name: a program sees $name, which no header of include/ declares${TEST_LIBRARY:+ for this library}.";
      undeclared_count=$((undeclared_count + 1));
    fi;
  done <<< "$visible_names" >&2;
  if [ "$undeclared_count" -gt 0 ]; then
    fail "a program can have one of the names above for something of its own, and the linker doesn't say so. Make it static when one file uses it. When several files share it, write _internal_ behind the prefix, which hides it.";
  fi;
}

# Function to create a shared and a static library.
#
# Arguments:
#   $1 - Its name.
#   $2 - The folder the two files go into.
#   $3 - The folder for the compiler's own files.
#   $4 - The name of the array with its sources.
#   $5 - The name of the array with its headers of include/.
#   $6... - What only this one links, before the flags of LINK.
#
# Usage:
#   build_library "$NAME" "$PROJECT_PATH/bin" "$build_path/library" OWN_SOURCES OWN_HEADERS;
build_library() {
  local library_name=$1;
  local library_path=$2;
  local build_path=$3;
  local -n library_sources=$4;
  local -n library_headers=$5;
  local library_objects=();
  local stack_flags=();
  if [ "$STRICT_WARNINGS" = 'yes' ]; then
    stack_flags=("$STACK_FLAG");
  fi;
  shift 5;
  find_shared_suffix "$PROJECT_PATH" '';
  clean_folder "$build_path";
  cd "$build_path" || exit 1;
  "$COMPILER" "${COMPILE_FLAGS[@]}" "${stack_flags[@]}" "${HARDENING_FLAGS[@]}" -c "${library_sources[@]}";
  if [ $? -ne 0 ]; then
    fail "the library did not compile.";
  fi;
  list_files library_objects '*.o' "$build_path";
  link_shared_library "$library_name" "$library_path" "${HARDENING_LINK_FLAGS[@]}" "${SHARED_LINK_FLAGS[@]}" "${library_objects[@]}" "$@" "${LINK_FLAGS[@]}";
  if [ $? -ne 0 ]; then
    fail "the shared library did not link.";
  fi;
  check_relro "$library_path/$library_name.so";
  check_visible_names "$library_path/$library_name.so" "${library_headers[@]}";
  ar rcs "$library_path/$library_name.a" "${library_objects[@]}";
  if [ $? -ne 0 ]; then
    fail "cannot create the static library.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
}

# Function to check that the library's C code is written one way: its names
# (see names.sh), its layout and comments (see style.sh), its statements (see
# statements.sh), the forms inside them (see forms.sh), and the types of pointers to
# functions (see signatures.sh), and what its headers say to a program (see
# headers.sh). It reads every C file but those a build makes, and
# the README's C code. Each word of both has the American spelling (see
# spelling.sh). It compares the functions of the headers that are there for double,
# float and long double (see types.sh). Then it checks that the README names each
# standard and paper of the library's own code (see sources.sh), each source, and each
# header in the steps that download them (see readme.sh), and that no example of it ends with a
# failure without saying why (see reasons.sh). And each entry of .github/coverage.txt has to name a
# line that is still there (see entries.sh).
#
# It goes on after a finding, so a library sees the mistakes of all these scripts in one run.
#
# Usage:
#   check_code_style;
#   end_after_findings;
check_code_style() {
  local code_files=();
  local code_file='';
  local named_files=();
  local library_files=();
  local header_files=();
  local source_files=();
  local status_name='';
  local exceptions_header="include/${NAME#lib}_rule_exceptions.h";
  while IFS= read -r -d '' code_file; do
    code_file=${code_file#./};
    code_files+=("$code_file");
    if [[ "$code_file" == include/* || "$code_file" == src/* ]]; then
      library_files+=("$code_file");
    fi;
    if [[ "$code_file" == include/*.h ]]; then
      header_files+=("$code_file");
    fi;
    if [[ "$code_file" == src/*.c ]]; then
      source_files+=("$code_file");
    fi;
  done < <(find . \( -path ./build -o -path ./bin -o -name '.?*' \) -prune -o -type f -name '*.[ch]' -print0 | sort -z);
  named_files=("${code_files[@]}");
  if [ -f README.md ]; then
    named_files+=(README.md);
  fi;
  "$SCRIPTS_PATH/names.sh" "$ALLOWED_NAMES" "$FUNCTION_PREFIXES" "${named_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the names above don't follow the rule. A name that can't goes into ALLOWED_NAMES, in library.conf.";
  fi;
  "$SCRIPTS_PATH/style.sh" "${named_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the places above are not written the way the code style asks. README.md of c-library-ci lists the rules.";
  fi;
  LONGEST_FUNCTION="$LONGEST_FUNCTION" STATUS_HEADER="$STATUS_HEADER" ENUMS_WITHOUT_OK="$ENUMS_WITHOUT_OK" "$SCRIPTS_PATH/statements.sh" "${named_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the statements above do too much, or use what the rules leave out. README.md of c-library-ci lists the rules.";
  fi;
  # An entry for a status that is gone would stay for ever.
  for status_name in $ENUMS_WITHOUT_OK; do
    if [[ "$status_name" != *_status ]] || ! grep -qsE "enum $status_name \{" "include/$STATUS_HEADER"; then
      note_finding "library.conf: STATUS_WITHOUT_OK holds $status_name, which is no status of include/$STATUS_HEADER.";
    fi;
  done;
  "$SCRIPTS_PATH/exceptions.sh" "$RULE_EXCEPTIONS" "$exceptions_header" "${header_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the functions above don't fit RULE_EXCEPTIONS, in library.conf. README.md of c-library-ci says what belongs there.";
  fi;
  RULE_EXCEPTIONS="$RULE_EXCEPTIONS" EXCEPTIONS_HEADER="$exceptions_header" "$SCRIPTS_PATH/forms.sh" "${named_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the forms above have a plainer one. README.md of c-library-ci lists the rules.";
  fi;
  "$SCRIPTS_PATH/signatures.sh" "${code_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the pointers to functions above need a type with a name. README.md of c-library-ci lists the rules.";
  fi;
  LIBRARY_NAME="$NAME" FUNCTION_PREFIXES="$FUNCTION_PREFIXES" HEADER_WITHOUT_THREADS="$HEADER_WITHOUT_THREADS" "$SCRIPTS_PATH/headers.sh" README.md "${header_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "a program doesn't find in the headers or in the README what is named above. README.md of c-library-ci says where it has to stand.";
  fi;
  "$SCRIPTS_PATH/types.sh" .github/types.txt "${header_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "a function has to do the same for double, float and long double. README.md of c-library-ci says how a difference is listed.";
  fi;
  "$SCRIPTS_PATH/spelling.sh" "${named_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the words above need the American spelling, so that each word has one in all files.";
  fi;
  "$SCRIPTS_PATH/sources.sh" README.md "${library_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the README leaves out the sources above. README.md of c-library-ci says where they stand.";
  fi;
  if [ -f README.md ]; then
    LIBRARY_NAME="$NAME" "$SCRIPTS_PATH/readme.sh" README.md LICENSE "${source_files[@]}" "${header_files[@]}" >&2;
    if [ $? -ne 0 ]; then
      note_finding "the README needs the changes above. README.md of c-library-ci lists the rules.";
    fi;
    "$SCRIPTS_PATH/reasons.sh" README.md "${header_files[@]}" >&2;
    if [ $? -ne 0 ]; then
      note_finding "the examples above can end with a failure and say nothing. README.md of c-library-ci tells what counts as a reason.";
    fi;
  fi;
  "$SCRIPTS_PATH/entries.sh" >&2;
  if [ $? -ne 0 ]; then
    note_finding "the entries above name no line of the code any more. The coverage job would say it too, after all tests.";
  fi;
}

# Function to check that a library under Apache-2.0 has its license, and names its author in each
# file of code (see license.sh): the C files, the scripts and the workflows.
#
# Arguments:
#   $1 - The version of the release that gets its files now; empty when there is none.
#
# Usage:
#   check_license '1.2.0';
check_license() {
  local release_version=$1;
  local code_files=();
  local code_file='';
  while IFS= read -r -d '' code_file; do
    code_files+=("${code_file#./}");
  done < <(find . \( -path ./build -o -path ./bin -o -path ./.git \) -prune -o -type f \( -name '*.[ch]' -o -name '*.sh' -o -path './.github/workflows/*.y*ml' \) -print0 | sort -z);
  RELEASE_VERSION="$release_version" "$SCRIPTS_PATH/license.sh" "$NAME" README.md "${code_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    fail "the places above don't say whose library this is, or what its license asks for. README.md of c-library-ci lists the rules.";
  fi;
}

# Function to check that the shared library has a version, and that the README and UPGRADING.md
# name the files that a release gets (see release_files.sh). A library that has only headers makes
# none.
#
# Arguments:
#   $1 - The version of the release that gets its files now; empty when there is none.
#
# Usage:
#   check_release_files '1.2.0';
check_release_files() {
  local release_version=$1;
  local release_files=();
  local library_name='';
  if [ ! -d "$PROJECT_PATH/src" ]; then
    return;
  fi;
  find_shared_suffix "$PROJECT_PATH" '';
  if [ "$SHARED_SUFFIX" = '.so' ]; then
    fail "the shared library has no version, so its file is $NAME.so, and not $NAME.so.<main version>. Write the line \"version: 1.0.0\" into CITATION.cff, with the version of the next release. README.md of c-library-ci says why the name needs it.";
  fi;
  for library_name in "$NAME" ${TEST_LIBRARY:+"${NAME}_test"}; do
    release_files+=("$library_name$SHARED_SUFFIX" "$library_name.a");
  done;
  RELEASE_VERSION="$release_version" "$SCRIPTS_PATH/release_files.sh" "$NAME" "${SHARED_SUFFIX#.so.}" README.md UPGRADING.md "${release_files[@]}" >&2;
  if [ $? -ne 0 ]; then
    fail "the places above don't name the files of the next release. README.md of c-library-ci lists the rules.";
  fi;
}

# Function to write each C block of README.md to a file of its own,
# block_<line>.c, where <line> is the block's first line in the README. A
# #line at the top makes the compiler name the README's lines.
#
# Arguments:
#   $1 - The README.
#   $2 - An empty folder for the files.
#
# Usage:
#   extract_readme_blocks "$PROJECT_PATH/README.md" "$build_path";
extract_readme_blocks() {
  local readme_file=$1;
  local blocks_path=$2;
  local readme_lines=();
  local number=0;
  local line='';
  local first_line=0;
  local block_file='';     # Empty outside a block.
  mapfile -t readme_lines < "$readme_file";
  if [ $? -ne 0 ]; then
    fail "cannot read $readme_file.";
  fi;
  for number in "${!readme_lines[@]}"; do
    line=${readme_lines[number]};
    if [[ -n "$block_file" && "$line" =~ $FENCE_END_PATTERN ]]; then
      block_file='';
      continue;
    fi;
    if [[ -z "$block_file" && "$line" =~ $CODE_FENCE_PATTERN ]]; then
      first_line=$((number + 2));
      printf -v block_file '%s/block_%05d.c' "$blocks_path" "$first_line";
      line="#line $first_line \"README.md\"";
    fi;
    if [ -z "$block_file" ]; then
      continue;
    fi;
    printf '%s\n' "$line" >> "$block_file";
    if [ $? -ne 0 ]; then
      fail "cannot write $block_file.";
    fi;
  done;
}

# Function to check that the README's C code includes the installed headers,
# this library's and its pins', with angle brackets. With quotes, a file of
# that name beside the user's program is taken first.
#
# Arguments:
#   $1... - The files with the blocks.
#
# Usage:
#   check_readme_includes "${blocks[@]}";
check_readme_includes() {
  local block='';
  local included_names='';
  local included_name='';
  for block in "$@"; do
    included_names=$(sed -nE 's/^[[:space:]]*#[[:space:]]*include[[:space:]]*"([^"]+)".*/\1/p' "$block");
    for included_name in $included_names; do
      if [ -f "$PROJECT_PATH/include/$included_name" ] || [ -f "$PINS_PATH/include/$included_name" ]; then
        fail "README.md: write #include <$included_name>, as for every installed header.";
      fi;
    done;
  done;
}

# Function to read the commands of the README that link a program. Each entry of
# LINK_COMMANDS has the libraries of one, such as "-ljson -lm" or "libjson.a -lm".
#
# Arguments:
#   $1 - The README.
#
# Usage:
#   read_link_commands "$PROJECT_PATH/README.md";
read_link_commands() {
  local readme_file=$1;
  local line='';
  local word='';
  local words=();
  local libraries='';
  while IFS= read -r line; do
    if [[ ! "$line" =~ $LINK_COMMAND_PATTERN || " $line " == *' -c '* ]]; then
      continue;
    fi;
    read -ra words <<< "$line";
    libraries='';
    for word in "${words[@]}"; do
      if [[ "$word" == -l* || "$word" == *.a || "$word" == '-pthread' || "$word" == '-fopenmp' ]]; then
        libraries+="${libraries:+ }$word";
      fi;
    done;
    LINK_COMMANDS+=("$libraries");
  done < "$readme_file";
}

# Function to find the libraries of a command: it fills LINK_WORDS, with the path of each
# static library. It returns 1 when one isn't there: the folder in DEV_PREFIX may have
# only the shared ones.
#
# Arguments:
#   $1 - The libraries, an entry of LINK_COMMANDS.
#
# Usage:
#   if find_libraries 'libjson.a libstr.a -lm'; then
find_libraries() {
  local libraries=$1;
  local word='';
  local words=();
  LINK_WORDS=();
  read -ra words <<< "$libraries";
  for word in "${words[@]}"; do
    if [[ "$word" == *.a ]]; then
      word=${word##*/};
      if [ -f "$PROJECT_PATH/bin/$word" ]; then
        word="$PROJECT_PATH/bin/$word";
      else
        word="$PINS_PATH/lib/$word";
      fi;
      if [ ! -f "$word" ]; then
        return 1;
      fi;
    fi;
    LINK_WORDS+=("$word");
  done;
}

# Function to check that a user can link each example with a command of the README, and
# that each command links one. LINK of library.conf, which the job uses, can name a
# library that the commands leave out.
#
# Arguments:
#   $1 - The folder for the programs.
#   $2... - The files with the examples.
#
# Usage:
#   check_link_commands "$build_path" "${examples[@]}";
check_link_commands() {
  local build_path=$1;
  local libraries='';
  local example='';
  local command_count=0;
  local links_one=0;
  local -A is_linked=();
  local -A problems=();
  shift 1;
  for libraries in "${LINK_COMMANDS[@]}"; do
    if ! find_libraries "$libraries"; then
      continue;
    fi;
    command_count=$((command_count + 1));
    links_one=0;
    for example in "$@"; do
      "$COMPILER" -std="$C_STANDARD" -I"$PROJECT_PATH/include" -I"$PINS_PATH/include" -o "$build_path/linked.app" "$example" -L"$PROJECT_PATH/bin" -L"$PINS_PATH/lib" -Wl,-rpath-link,"$PINS_PATH/lib" "${LINK_WORDS[@]}" > "$build_path/linked.txt" 2>&1;
      if [ $? -eq 0 ]; then
        links_one=1;
        is_linked[$example]=1;
      else
        problems[$example]=$(< "$build_path/linked.txt");
      fi;
    done;
    if [[ "$links_one" -eq 0 && "$#" -gt 0 ]]; then
      cat "$build_path/linked.txt" >&2;
      fail "README.md: the command with \"$libraries\" links none of the examples. It names each library whose functions they call.";
    fi;
  done;
  for example in "$@"; do
    if [[ "$command_count" -gt 0 && -z "${is_linked[$example]:-}" ]]; then
      echo "${problems[$example]}" >&2;
      fail "README.md: no gcc command links the example in ${example##*/}, whose number is its first line. A command names each library whose functions the example calls.";
    fi;
  done;
}

# Function to compile one example as a user would, against the built library, to run it, and
# to compare what it prints with the README.
#
# Arguments:
#   $1 - The file with the example.
#   $2 - The example's number in the README, from 1.
#   $3 - An empty folder for it.
#
# Usage:
#   run_readme_example "$build_path/block_00082.c" 1 "$build_path/example_1";
run_readme_example() {
  local source_file=$1;
  local example_number=$2;
  local run_path=$3;
  local library_flags=();
  local line='';
  local name='';
  line=${source_file##*_};
  line=$((10#${line%.c}));
  name="README.md: example $example_number, on line $line,";
  if [ -d "$PROJECT_PATH/src" ]; then
    library_flags=(-L"$PROJECT_PATH/bin" ${TEST_LIBRARY:+-l"${NAME#lib}_test"} -l"${NAME#lib}");
  fi;
  "$COMPILER" -std="$C_STANDARD" "${EXAMPLE_FLAGS[@]}" -I"$PROJECT_PATH/include" -I"$PINS_PATH/include" -o "$run_path.app" "$source_file" "${library_flags[@]}" "${LINK_FLAGS[@]}";
  if [ $? -ne 0 ]; then
    fail "$name does not compile.";
  fi;
  read_blocks_behind "$PROJECT_PATH/README.md" "$line";
  find_shown_output "$name" "$example_number";
  with_memory_limit run_example_program "$name" "$example_number" "$run_path";
  compare_example_output "$name" "$example_number" "$run_path.txt";
}

# Function to compile and run the examples of README.md: its C blocks with a
# main(). The others are fragments, which can't be compiled on their own.
#
# Arguments:
#   $1 - The folder for the examples.
#
# Usage:
#   check_readme "$PROJECT_PATH/build/unit-tests/readme";
check_readme() {
  local build_path=$1;
  local blocks=();
  local block='';
  local example_count=0;
  local example_number='';
  local examples=();
  LINK_COMMANDS=();
  COMPARED_COUNT=0;
  clean_folder "$build_path";
  if [ -f "$PROJECT_PATH/README.md" ]; then
    extract_readme_blocks "$PROJECT_PATH/README.md" "$build_path";
    read_link_commands "$PROJECT_PATH/README.md";
  fi;
  list_files blocks 'block_*.c' "$build_path";
  check_readme_includes "${blocks[@]}";
  for block in "${blocks[@]}"; do
    if grep -qE "$MAIN_PATTERN" "$block"; then
      example_count=$((example_count + 1));
      examples+=("$block");
      run_readme_example "$block" "$example_count" "$build_path/example_$example_count";
    fi;
  done;
  for example_number in $FAILING_EXAMPLES; do
    if [ "$example_number" -gt "$example_count" ]; then
      fail "library.conf: FAILING_EXAMPLES names example $example_number, but README.md has $example_count.";
    fi;
  done;
  for example_number in "${!EXAMPLE_FILES[@]}" "${!DIFFERENCE_REASONS[@]}"; do
    if [ "$example_number" -gt "$example_count" ]; then
      fail "library.conf: SPECIAL_EXAMPLES names example $example_number, but README.md has $example_count.";
    fi;
  done;
  check_link_commands "$build_path" "${examples[@]}";
  if [ "$example_count" -eq 0 ]; then
    echo "README.md: there is no example that can run, because no C block has an int main(). ${#blocks[@]} fragment(s) left out.";
    return 0;
  fi;
  echo "README.md: $example_count example(s) compiled and run, $((${#blocks[@]} - example_count)) fragment(s) left out.";
  echo "README.md: $COMPARED_COUNT of $example_count example(s) print what the README shows.";
}

# Function to check that the README names each library that a program needs too, with the
# version of deps.txt, and that its links to releases name the right ones (see requirements.sh).
#
# Usage:
#   check_requirements;
check_requirements() {
  local pins_file='.github/deps.txt';
  local parts=();
  local status=0;
  if [[ ! -f README.md || ! -f "$pins_file" ]]; then
    return;
  fi;
  list_files parts '*.h' "$PROJECT_PATH/include";
  if [ -d "$PROJECT_PATH/src" ]; then
    parts+=("$PROJECT_PATH/bin/$NAME.so" ${TEST_LIBRARY:+"$PROJECT_PATH/bin/${NAME}_test.so"});
  fi;
  "$SCRIPTS_PATH/requirements.sh" README.md "$pins_file" "$PINS_PATH" "${parts[@]}" >&2;
  status=$?;
  if [ "$status" -gt 1 ]; then
    fail "cannot compare the README with $pins_file.";
  fi;
  if [ "$status" -ne 0 ]; then
    fail "the README leaves out a library or names a wrong version, as the lines above say. The tests ran with the versions of $pins_file.";
  fi;
}

# Function to check that a library with threads has turned on the job that looks at them.
# A call counts only where no comment and no text can begin before it on its line.
#
# Usage:
#   check_threads_setting;
check_threads_setting() {
  local files=();
  local thread_file='';
  local starter='';
  local advice='set THREADS="yes" in library.conf. Then the job thread-sanitizer looks for two threads that use the same memory at once.';
  if [ "$THREADS" = 'yes' ]; then
    return 0;
  fi;
  list_files files '*.[ch]' "$PROJECT_PATH/include" "$PROJECT_PATH/src" "$PROJECT_PATH/tests";
  thread_file=$(grep -lE '^[[:blank:]]*#[[:blank:]]*include[[:blank:]]*<threads\.h>' "${files[@]}" < /dev/null | head -n 1);
  if [ -n "$thread_file" ]; then
    fail "${thread_file#"$PROJECT_PATH/"} includes <threads.h>: $advice";
  fi;
  for starter in $THREAD_STARTERS; do
    thread_file=$(grep -lE "^[^*/\"]*\b$starter\(" "${files[@]}" < /dev/null | head -n 1);
    if [ -n "$thread_file" ]; then
      fail "${thread_file#"$PROJECT_PATH/"} calls $starter(): $advice";
    fi;
  done;
}

# Function to check the code style, to build the library and its tests into bin/, to
# run the tests, and to check the README's requirements and examples, and the license.
#
# Usage:
#   run_unit_tests;
run_unit_tests() {
  local build_path="$PROJECT_PATH/build/unit-tests";
  prepare_flags;
  find_library_files "$PROJECT_PATH" "$TEST_LIBRARY";
  check_test_library;
  clean_folder "$build_path";
  clean_folder "$PROJECT_PATH/bin";
  check_threads_setting;
  check_code_style;
  check_source_calls;
  end_after_findings;
  check_headers "$build_path/headers";
  check_compiled_calls "$build_path/calls" "$build_path/headers";
  build_tests "$PROJECT_PATH/bin" "$build_path";
  # A library without src/ is header-only.
  if [ -d "$PROJECT_PATH/src" ]; then
    build_library "$NAME" "$PROJECT_PATH/bin" "$build_path/library" OWN_SOURCES OWN_HEADERS;
  fi;
  # The second one may use what the first one's headers declare, and nothing else of it.
  if [ -n "$TEST_LIBRARY" ]; then
    build_library "${NAME}_test" "$PROJECT_PATH/bin" "$build_path/test-library" TEST_SOURCES TEST_HEADERS -Wl,-z,defs -L"$PROJECT_PATH/bin" -l"${NAME#lib}";
  fi;
  build_languages "$build_path";
  with_memory_limit run_tests "$PROJECT_PATH/bin" "$build_path";
  with_memory_limit run_tests_together "$build_path";
  check_test_lines "$build_path/run_1.txt";
  check_requirements;
  check_readme "$build_path/readme";
  # This is last, so that the tests run for a new file that doesn't name its author yet.
  check_license '';
}

# Function to run a script of the library with the settings of the shared jobs. The script is read
# into this one, so it has the compiler, the flags, the folders of the pins and the functions of
# this file. It starts in the library's folder, and BUILD_PATH is an empty folder for its files.
#
# Arguments:
#   $1    - The script, from the library's folder. It is in .github/.
#   $2... - What the script gets.
#
# Usage:
#   run_library_script .github/checks/planted_mistakes.sh;
run_library_script() {
  local script_file=$1;
  local script_name='';
  if [[ "$script_file" != .github/*.sh || "$script_file" == *..* || ! -f "$PROJECT_PATH/$script_file" ]]; then
    fail "run needs a script of the library, such as .github/build.sh run .github/checks/example.sh. There is no script \"$script_file\" in .github/.";
  fi;
  shift;
  script_name=$(basename "$script_file" .sh);
  BUILD_PATH="$PROJECT_PATH/build/run/$script_name";
  prepare_flags;
  clean_folder "$BUILD_PATH";
  source "$PROJECT_PATH/$script_file" "$@";
  if [ $? -ne 0 ]; then
    fail "$script_file failed.";
  fi;
}

# Function to run the tests with clang's check for undefined behavior. A program that it stops
# says nothing, so the last line of the tests tells how far they came.
#
# Arguments:
#   $1 - The folder of the job.
#
# Usage:
#   run_clang_check "$PROJECT_PATH/build/sanitizers";
run_clang_check() {
  local build_path="$1/clang";
  local COMPILER='clang';
  local JOB='clang';   # So its pins have a folder of their own.
  local last_line='';
  local exit_code=0;
  echo "==> the tests with clang's check for undefined behavior";
  "$COMPILER" --version | head -n 1;
  prepare_flags "${CLANG_FLAGS[@]}";
  clean_folder "$build_path";
  build_tests "$build_path" "$build_path";
  build_languages "$build_path";

  # In a shell of its own, so that this one can say more when the tests fail.
  (with_memory_limit run_tests "$build_path" "$build_path" > "$build_path/run.txt" 2> "$build_path/errors.txt");
  exit_code=$?;
  if [ "$exit_code" -ne 0 ]; then
    print_failures "$build_path/run.txt";
    tail -n 20 "$build_path/errors.txt" >&2;
    if [ "$exit_code" -eq "$STOPPED_CODE" ]; then
      exit "$STOPPED_CODE";
    fi;
    last_line=$(tail -n 1 "$build_path/run.txt");
    fail "the tests pass with gcc's sanitizers, and not with clang's check for undefined behavior. It stops a program without a word at a mistake, such as an address that is made from NULL. When no check of the tests failed, the mistake comes after the last line that they printed: $last_line";
  fi;
  echo "The tests passed with clang's check too.";
}

# Function to run the tests under the sanitizers, which end the run at the
# first finding: first gcc's, and then clang's check for undefined behavior.
#
# Usage:
#   run_sanitizers;
run_sanitizers() {
  local build_path="$PROJECT_PATH/build/sanitizers";
  local token=${GH_TOKEN:-};   # clang needs pins of its own, and prepare_flags() removes it.
  if ! command -v clang > /dev/null; then
    fail "clang is not installed.";
  fi;
  prepare_flags "${SANITIZER_FLAGS[@]}";
  clean_folder "$build_path";
  build_tests "$build_path" "$build_path";
  build_languages "$build_path";
  with_memory_limit run_tests "$build_path" "$build_path";
  GH_TOKEN=$token run_clang_check "$build_path";
}

# Function to run the tests under the thread sanitizer, when the library has threads. It
# reports every finding, and fails after the last one.
#
# Usage:
#   run_thread_sanitizer;
run_thread_sanitizer() {
  local build_path="$PROJECT_PATH/build/thread-sanitizer";
  check_threads_setting;
  if [ "$THREADS" = 'no' ]; then
    echo "==> no file includes <threads.h>, and library.conf sets no THREADS: there is nothing to look at.";
    return 0;
  fi;
  prepare_flags "${THREAD_SANITIZER_FLAGS[@]}";
  JOB_SOURCES=("$SCRIPTS_PATH/thread_functions.c");
  clean_folder "$build_path";
  build_tests "$build_path" "$build_path";
  build_languages "$build_path";
  with_memory_limit run_tests "$build_path" "$build_path";
}

# Function to run the tests under Valgrind's Memcheck, which fails on any
# error and on any lost block.
#
# Valgrind computes a long double with a double's precision. A test that needs
# more asks for it at run time, as README.md says. The tests take several times
# more memory here than in the other jobs.
#
# Usage:
#   run_valgrind;
run_valgrind() {
  local build_path="$PROJECT_PATH/build/valgrind";
  if ! command -v valgrind > /dev/null; then
    fail "Valgrind is not installed.";
  fi;
  prepare_flags;
  clean_folder "$build_path";
  build_tests "$build_path" "$build_path";
  build_languages "$build_path";
  with_memory_limit run_tests "$build_path" "$build_path" valgrind "${VALGRIND_FLAGS[@]}";
}

# Function to find out if a header of a library changes with a macro. The two headers for the
# analyzer don't count: a program doesn't include them.
#
# Arguments:
#   $1 - The macro.
#   $2 - The library's headers without their ending, such as "$PINS_PATH/include/word".
#
# Returns:
#   0 when one does.
#
# Usage:
#   if is_macro_asked WORD_FOR_ANALYZER "$PINS_PATH/include/word"; then
is_macro_asked() {
  local header='';
  for header in "$2.h" "$2"_*.h; do
    if [[ ! -f "$header" || "$header" == "$2"_analyzer*.h ]]; then
      continue;
    fi;
    # A comment behind the condition asks for nothing.
    if grep -qE "^ *# *(if|ifdef|ifndef|elif) (.*[^A-Za-z0-9_])?$1([^A-Za-z0-9_]|\$)" <(sed 's!/[/*].*!!' "$header"); then
      return 0;
    fi;
  done;
  return 1;
}

# Function to put the analyzer headers of the pinned libraries in the place of
# their own headers.
#
# gcc's analyzer knows C's functions by their names, and sees nothing behind
# other ones. A library can bring word_analyzer.h, which shows it what the
# functions of word.h do. This job then has a word.h of its own, which includes
# that header, in a folder that is searched first. So a source gets it where it
# includes <word.h>, after its own #define lines, which -include would precede.
#
# Another header of the library includes word.h from its own folder, and never gets that one. So a
# library can bring word_analyzer_functions.h, which word.h includes when WORD_FOR_ANALYZER is there.
# Then this macro is set, and no header is replaced, whether there is a word_analyzer.h or not.
#
# Arguments:
#   $1 - The folder of the pins: PINS_PATH or TEST_PINS_PATH.
#   $2 - The folder for the job's own headers.
#   $3 - The name of the array with the flags of the sources that include them.
#
# Usage:
#   add_analyzer_headers "$PINS_PATH" "$build_path/include" COMPILE_FLAGS;
add_analyzer_headers() {
  local pins_path=$1;
  local headers_path=$2;
  local -n flags_of_the_sources=$3;
  local analyzer_headers=();
  local function_headers=();
  local analyzer_header='';
  local analyzer_name='';
  local header_name='';
  local macro_name='';
  if [ -z "$pins_path" ]; then
    return 0;
  fi;
  # The library's other headers include word.h from their own folder, so a macro reaches them too, and
  # another file in the place of word.h doesn't.
  list_files function_headers '*_analyzer_functions.h' "$pins_path/include";
  for analyzer_header in "${function_headers[@]}"; do
    analyzer_name=${analyzer_header##*/};
    macro_name="${analyzer_name%_analyzer_functions.h}_FOR_ANALYZER";
    # With another name in the headers, the macro would change nothing.
    if ! is_macro_asked "${macro_name^^}" "${analyzer_header%_analyzer_functions.h}"; then
      fail "a pinned library brings $analyzer_name, but no other header of it asks for ${macro_name^^}.";
    fi;
    flags_of_the_sources+=(-D"${macro_name^^}");
    echo "==> ${macro_name^^} shows the functions of $analyzer_name";
  done;

  list_files analyzer_headers '*_analyzer.h' "$pins_path/include";
  for analyzer_header in "${analyzer_headers[@]}"; do
    analyzer_name=${analyzer_header##*/};
    if [ -f "${analyzer_header%.h}_functions.h" ]; then
      continue;
    fi;
    header_name="${analyzer_name%_analyzer.h}.h";
    # With a wrong name, no source would ever get it.
    if [ ! -f "$pins_path/include/$header_name" ]; then
      fail "a pinned library brings $analyzer_name, but no $header_name that it could stand for.";
    fi;
    if [ ! -d "$headers_path" ]; then
      mkdir "$headers_path" || exit 1;
      flags_of_the_sources=(-I"$headers_path" "${flags_of_the_sources[@]}");
    fi;
    printf '#include "%s"\n' "$analyzer_header" > "$headers_path/$header_name" || exit 1;
    echo "==> $analyzer_name takes the place of $header_name";
  done;
}

# Function to compile the library and its tests with gcc's static analyzer.
#
# Usage:
#   run_analyzer;
run_analyzer() {
  local build_path="$PROJECT_PATH/build/analyzer";
  local level='';
  prepare_flags;
  clean_folder "$build_path";
  add_analyzer_headers "$PINS_PATH" "$build_path/include" COMPILE_FLAGS;
  add_analyzer_headers "$TEST_PINS_PATH" "$build_path/test-include" TEST_COMPILE_FLAGS;
  for level in $ANALYZER_LEVEL; do
    echo "==> the analyzer at $level";
    clean_folder "$build_path/$level";
    # The last level on the command line counts.
    COMPILE_FLAGS+=("$level");
    build_tests "$build_path/$level" "$build_path/$level";
  done;
}

# Function to look for headers that a file includes and doesn't use (see includes.sh).
#
# Arguments:
#   $1... - The compiler's flags that say how to read a file.
#
# Usage:
#   check_includes "${library_flags[@]}" || status=1;
check_includes() {
  local files=();
  list_files files '*.[ch]' "$PROJECT_PATH/include" "$PROJECT_PATH/src" "$PROJECT_PATH/tests";
  COMPILER="$COMPILER" "$SCRIPTS_PATH/includes.sh" "${files[@]#"$PROJECT_PATH/"}" -- "$@" >&2;
}

# Function to check the headers of the README's examples in the same way.
#
# Arguments:
#   $1    - The folder for the examples.
#   $2... - The compiler's flags that say how to read a file.
#
# Usage:
#   check_example_includes "$PROJECT_PATH/build/linters/readme" "${library_flags[@]}" || status=1;
check_example_includes() {
  local build_path=$1;
  local examples=();
  shift;
  if [ ! -f "$PROJECT_PATH/README.md" ]; then
    return 0;
  fi;
  clean_folder "$build_path";
  extract_readme_blocks "$PROJECT_PATH/README.md" "$build_path";
  mapfile -t examples < <(grep -lE "$MAIN_PATTERN" "$build_path"/block_*.c 2>/dev/null);
  if [ "${#examples[@]}" -eq 0 ]; then
    return 0;
  fi;
  # The script reads the files from the folder where it runs.
  (
    cd "$build_path" || exit 1;
    COMPILER="$COMPILER" "$SCRIPTS_PATH/includes.sh" "${examples[@]##*/}" -- "$@" -I"$PROJECT_PATH/include" -I"$PINS_PATH/include" >&2;
  )
}

# Function to let clang-query look at the files of run_linters() (see queries.sh). A public header
# is read on its own too: a header-only library has no source that includes it.
#
# Usage:
#   findings=$(ask_about_files);
ask_about_files() {
  local library_files=("${public_headers[@]}" "${library_sources[@]}");
  local status=0;
  if [ "${#library_files[@]}" -gt 0 ]; then
    # A header of the library for tests may include one of a library that only the tests use.
    "$SCRIPTS_PATH/queries.sh" "$CHECKS_OFF" "$QUERY_EXCEPTIONS" "${library_files[@]#"$PROJECT_PATH/"}" -- "${library_flags[@]}" ${TEST_LIBRARY:+"${TEST_COMPILE_FLAGS[@]}"} || status=1;
  fi;
  if [ "${#test_sources[@]}" -gt 0 ]; then
    "$SCRIPTS_PATH/queries.sh" "$CHECKS_OFF" '' "${test_sources[@]#"$PROJECT_PATH/"}" -- "${library_flags[@]}" "${TEST_COMPILE_FLAGS[@]}" "${test_flags[@]}" || status=1;
  fi;
  return "$status";
}

# Function to show the arguments of public functions that can change places while the compiler
# says nothing (see arguments.sh). They are no mistakes, so the job passes with them.
#
# Arguments:
#   $1... - The headers and the sources, then "--", and the compiler's flags that say how to
#           read a file.
#
# Usage:
#   show_arguments include/csv.h src/csv.c -- "${library_flags[@]}";
show_arguments() {
  local places='';
  places=$("$SCRIPTS_PATH/arguments.sh" "$@");
  if [ $? -ne 0 ]; then
    fail "the list of the arguments that can change places is not complete.";
  fi;
  if [ -n "$places" ]; then
    echo "==> arguments that can change places without a word of the compiler. This is a list, and no mistake:";
    echo "$places";
  fi;
}

# Function to find the newest release that isn't later than a version. It sets EARLIER_TAG, which
# is empty when there is none.
#
# Arguments:
#   $1 - The version, such as 2.1.0. RELEASE_TAGS holds the releases.
#
# Usage:
#   find_earlier_release 2.1.0;
find_earlier_release() {
  local version=$1;
  local tag='';
  local later_tag='';
  EARLIER_TAG='';
  for tag in "${RELEASE_TAGS[@]}"; do
    later_tag=$(printf '%s\n' "$tag" "v$version" | sort -V | tail -n 1);
    if [ "$later_tag" != "v$version" ]; then
      return;
    fi;
    EARLIER_TAG=$tag;
  done;
}

# Function to compare the public headers with those of the last release (see interface.sh), and to
# show what is different for a program.
#
# A new version with the same main version is a promise: a program that was built with the release
# goes on with it. So nothing may be gone or changed then, but for the names of
# COMPATIBLE_CHANGES. Without that, a program that is already installed would call a function that
# has other parameters, or read the wrong field of a struct.
#
# GitHub runs the job of a library in its own repository, and the token of the job reads that one.
# So releases that nobody can read are an error there. Everywhere else the log says that nothing was
# compared: a computer may have no network, and a private library no token.
#
# Usage:
#   compare_with_release;
compare_with_release() {
  local release_path="$PROJECT_PATH/build/release";
  local version='';
  local changes='';
  local change='';
  local name='';
  local broken_count=0;
  if [ -n "${DEV_PREFIX:-}" ]; then
    return 0;
  fi;
  version=$(sed -nE "$WHOLE_CITED_VERSION" "$PROJECT_PATH/CITATION.cff" 2> /dev/null);
  if [ -z "$version" ]; then
    echo "Warning: CITATION.cff has no version of $NAME, so its headers are compared with no release." >&2;
    return 0;
  fi;
  if [[ "${GITHUB_REPOSITORY:-}" == */"$NAME" ]]; then
    try_again "cannot read the releases of $NAME, to compare its headers with the last one" list_releases "$NAME";
  elif ! list_releases "$NAME"; then
    echo "Warning: the releases of $NAME can't be read, so its headers are compared with none." >&2;
    return 0;
  fi;
  find_earlier_release "$version";
  if [ -z "$EARLIER_TAG" ]; then
    return 0;
  fi;
  try_again "cannot fetch $NAME $EARLIER_TAG" fetch_pin "$NAME" "refs/tags/$EARLIER_TAG" "$release_path";
  changes=$("$SCRIPTS_PATH/interface.sh" "$release_path/include" "$PROJECT_PATH/include");
  if [ $? -ne 0 ]; then
    fail "the headers can't be compared with those of $EARLIER_TAG.";
  fi;
  if [ -z "$changes" ]; then
    echo "==> the public headers promise the same as those of $EARLIER_TAG.";
    return 0;
  fi;
  echo "==> what is different for a program since $EARLIER_TAG:";
  echo "$changes";

  # A new main version may change everything, and the work after a release says nothing yet.
  if [[ "$EARLIER_TAG" == "v$version" || "${EARLIER_TAG%%.*}" != "v${version%%.*}" ]]; then
    return 0;
  fi;
  while IFS= read -r change; do
    name=${change#*: };
    name=${name%%: *};
    name=${name%'()'};
    name=${name#struct };
    if [[ "$change" != 'new: '* && " $COMPATIBLE_NAMES " != *" $name "* ]]; then
      broken_count=$((broken_count + 1));
    fi;
  done <<< "$changes";
  if [ "$broken_count" -gt 0 ]; then
    fail "$version has the same main version as $EARLIER_TAG, so a program that was built with that one has to go on with it. What is gone or changed above needs a new main version. When a change breaks no program, name it in COMPATIBLE_CHANGES of library.conf, with the reason.";
  fi;
}

# Function to let clang-query, clang-tidy and cppcheck look at the library and its tests
# (see queries.sh and linters.sh), and to look for headers without a use.
#
# They get the flags that say how to read a file, and none of the others: those
# are gcc's.
#
# Usage:
#   run_linters;
run_linters() {
  local public_headers=();
  local library_sources=();
  local test_sources=();
  local library_flags=();
  local test_flags=();
  local word='';
  local findings='';
  local finding='';
  local -A printed_findings=();
  local status=0;
  local include_status=0;
  local token=${OWN_TOKEN:-${GH_TOKEN:-}};   # It reads the releases at the end, and prepare_flags() removes it.
  prepare_flags;
  cd "$PROJECT_PATH" || exit 1;
  for word in "${COMPILE_FLAGS[@]}"; do
    if [[ "$word" =~ ^-(I|std=|march=) ]]; then
      library_flags+=("$word");
    fi;
  done;
  for word in $TEST_DEFINES; do
    test_flags+=(-D"$word");
  done;
  for word in $CHECKS_OFF; do
    echo "==> $word is off: library.conf names it in CHECKS_OFF.";
  done;

  # The tests have flags of their own. A header-only library has no source.
  list_files public_headers '*.h' "$PROJECT_PATH/include";
  list_files library_sources '*.c' "$PROJECT_PATH/src";
  list_files test_sources '*.c' "$PROJECT_PATH/tests";
  findings=$(ask_about_files) || status=1;
  if [ "${#library_sources[@]}" -gt 0 ]; then
    findings+=$'\n'$("$SCRIPTS_PATH/linters.sh" "$CHECKS_OFF" "${library_sources[@]#"$PROJECT_PATH/"}" -- "${library_flags[@]}") || status=1;
  fi;
  if [ "${#test_sources[@]}" -gt 0 ]; then
    findings+=$'\n'$("$SCRIPTS_PATH/linters.sh" "$CHECKS_OFF" "${test_sources[@]#"$PROJECT_PATH/"}" -- "${library_flags[@]}" "${TEST_COMPILE_FLAGS[@]}" "${test_flags[@]}") || status=1;
  fi;

  # A finding in a header comes with every file that includes it.
  while IFS= read -r finding; do
    if [[ -n "$finding" && -z "${printed_findings[$finding]:-}" ]]; then
      printed_findings[$finding]=1;
      echo "$finding" >&2;
    fi;
  done <<< "$findings";
  check_includes "${library_flags[@]}" "${TEST_COMPILE_FLAGS[@]}" "${test_flags[@]}" || include_status=1;
  check_example_includes "$PROJECT_PATH/build/linters/readme" "${library_flags[@]}" || include_status=1;
  if [ "$status" -ne 0 ]; then
    fail "clang-query, clang-tidy or cppcheck found the places above. README.md of c-library-ci says what each check asks for.";
  fi;
  if [ "$include_status" -ne 0 ]; then
    fail "a line #include has no use, stands too far down, or can't be read. The lines above say which one.";
  fi;
  # A header of TEST_LIBRARY may include one of a pin that only the tests have.
  show_arguments "${public_headers[@]#"$PROJECT_PATH/"}" "${library_sources[@]#"$PROJECT_PATH/"}" -- "${library_flags[@]}" "${TEST_COMPILE_FLAGS[@]}";
  check_release_files '';
  GH_TOKEN=$token compare_with_release;
}

# Function to print the name of the gcov that reads what the compiler wrote:
# gcov-14 for gcc-14.
#
# Outputs:
#   The command's name.
#
# Usage:
#   gcov_command=$(get_gcov_command);
get_gcov_command() {
  local compiler_name=${COMPILER##*/};
  local compiler_folder=${COMPILER%"$compiler_name"};
  local gcov_name=${compiler_name/gcc/gcov};
  # A program with another name that runs gcc has the usual gcov.
  if [ "$gcov_name" = "$compiler_name" ]; then
    compiler_folder='';
    gcov_name='gcov';
  fi;
  echo "$compiler_folder$gcov_name";
}

# Function to measure which lines and branches of src/ and include/ the tests
# run, and to compare the ones that don't run with .github/coverage.txt, and
# the result with the library's badges (see coverage.sh).
#
# Arguments:
#   $1 - "write" to write the list and the badges instead; empty to compare.
#
# Usage:
#   run_coverage write;
run_coverage() {
  local action=$1;
  local build_path="$PROJECT_PATH/build/coverage";
  local gcov_command='';
  local headers=();
  local record_files=();
  local record_file='';
  local gcov_status=0;
  # A line that gcov counted: the count, and the line's number.
  local counted_pattern='^ *([0-9]+\*?|#####|=====): *[0-9]+:';
  if [ -n "$action" ] && [ "$action" != 'write' ]; then
    fail "coverage has one argument, write, and not \"$action\".";
  fi;
  gcov_command=$(get_gcov_command);
  if ! command -v "$gcov_command" > /dev/null; then
    fail "$gcov_command is not installed.";
  fi;
  prepare_flags;
  # The last level on the command line counts.
  COMPILE_FLAGS+=("${COVERAGE_FLAGS[@]}");
  clean_folder "$build_path";
  build_tests "$build_path" "$build_path";
  build_languages "$build_path";
  with_memory_limit run_tests "$build_path" "$build_path";

  # gcov only knows what was compiled. Compiled alone, a header that no source
  # includes counts as well.
  list_files headers '*.h' "$PROJECT_PATH/include" "$PROJECT_PATH/src";
  if [ "${#headers[@]}" -gt 0 ]; then
    check_headers "$build_path/headers";
  fi;

  # Read the counts of each source of each test program, with a call for each.
  # In one call for all, gcov lists the ways out of a header's line once for
  # each source that includes it, as if the line had that many.
  list_files record_files '*.gcno' "$build_path";
  cd "$build_path" || exit 1;
  for record_file in "${record_files[@]}"; do
    LC_ALL=C "$gcov_command" --stdout --branch-probabilities --branch-counts "$record_file" >> counts.txt 2>> gcov-errors.txt;
    gcov_status=$?;
    if [ "$gcov_status" -ne 0 ]; then
      break;
    fi;
  done;
  # A header that was compiled alone never ran, and may have no functions. gcov
  # says so for each one.
  grep -v '/headers/\(tests/\)\?header_[0-9]*\.\(gcda:cannot open data file\|gcno:no functions found\)' gcov-errors.txt >&2;
  if [ "$gcov_status" -ne 0 ]; then
    fail "$gcov_command cannot read what the tests ran.";
  fi;
  # The tests themselves always have code, so their lines must be there.
  if ! grep -qE "$counted_pattern" counts.txt; then
    fail "$gcov_command shows no line of code. Its text may have another form than coverage.sh reads.";
  fi;
  cd "$PROJECT_PATH" || exit 1;
  "$SCRIPTS_PATH/coverage.sh" "$PROJECT_PATH" "$NAME" "$C_STANDARD" "$build_path/counts.txt" "$action";
  if [ $? -ne 0 ]; then
    fail "the tests leave out the places above, or the list or a badge is out of date. README.md of c-library-ci says what to do.";
  fi;
}

# Function to copy the built library and its headers where the compiler finds
# them, and its license to share/doc/: who passes the library on has to pass it on too. The
# library for tests goes there as well.
#
# Arguments:
#   $1 - The folder with lib/, include/ and share/.
#
# Usage:
#   install_library /usr/local;
install_library() {
  local install_path=$1;
  local public_headers=();
  local license_file='';
  local library_name='';
  list_files public_headers '*.h' "$PROJECT_PATH/include";
  if [ -d "$PROJECT_PATH/src" ]; then
    find_shared_suffix "$PROJECT_PATH" '';
    for library_name in "$NAME" ${TEST_LIBRARY:+"${NAME}_test"}; do
      if [ ! -f "$PROJECT_PATH/bin/$library_name$SHARED_SUFFIX" ]; then
        fail "there is no bin/$library_name$SHARED_SUFFIX: run .github/build.sh first.";
      fi;
    done;
  fi;
  mkdir -p "$install_path/lib" "$install_path/include" && cp "${public_headers[@]}" "$install_path/include/";
  if [ $? -ne 0 ]; then
    fail "cannot copy the headers into $install_path.";
  fi;
  # The file with the main version, the static library, and the link for the build of a program.
  # A main version that was there before stays beside the new one.
  if [ -d "$PROJECT_PATH/src" ]; then
    for library_name in "$NAME" ${TEST_LIBRARY:+"${NAME}_test"}; do
      cp "$PROJECT_PATH/bin/$library_name$SHARED_SUFFIX" "$PROJECT_PATH/bin/$library_name.a" "$install_path/lib/" \
        && add_plain_name "$library_name" "$install_path/lib";
      if [ $? -ne 0 ]; then
        fail "cannot copy the library into $install_path.";
      fi;
    done;
  fi;
  for license_file in LICENSE NOTICE; do
    if [ -f "$PROJECT_PATH/$license_file" ]; then
      mkdir -p "$install_path/share/doc/$NAME" && cp "$PROJECT_PATH/$license_file" "$install_path/share/doc/$NAME/";
      if [ $? -ne 0 ]; then
        fail "cannot copy $license_file into $install_path.";
      fi;
    fi;
  done;
}

# Function to attach the built files to a GitHub release: the two libraries,
# or the headers of a header-only library, and the license. The shared one has its main version
# in its name. A release can hold no link, so the README of the library makes it. A file that the
# README doesn't name isn't attached, because the steps there install another one.
#
# Arguments:
#   $1 - The release's tag.
#
# Usage:
#   attach_release_files v1.0.0;
attach_release_files() {
  local release_tag=$1;
  local release_files=();
  local release_file='';
  local library_name='';
  if [ -z "$release_tag" ]; then
    fail "attach needs the release's tag.";
  fi;
  if [ -d "$PROJECT_PATH/src" ]; then
    find_shared_suffix "$PROJECT_PATH" '';
    for library_name in "$NAME" ${TEST_LIBRARY:+"${NAME}_test"}; do
      release_files+=("$PROJECT_PATH/bin/$library_name$SHARED_SUFFIX" "$PROJECT_PATH/bin/$library_name.a");
    done;
  else
    list_files release_files '*.h' "$PROJECT_PATH/include";
  fi;
  for release_file in "${release_files[@]}"; do
    if [ ! -f "$release_file" ]; then
      fail "there is no $release_file: run .github/build.sh first.";
    fi;
  done;
  check_license "${release_tag#v}";
  check_release_files "${release_tag#v}";
  for release_file in "$PROJECT_PATH/LICENSE" "$PROJECT_PATH/NOTICE"; do
    if [ -f "$release_file" ]; then
      release_files+=("$release_file");
    fi;
  done;
  gh release upload "$release_tag" "${release_files[@]}" --clobber;
  if [ $? -ne 0 ]; then
    fail "cannot attach the files to the release $release_tag.";
  fi;
}
