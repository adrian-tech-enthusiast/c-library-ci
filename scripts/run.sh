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

# @file run.sh
# @brief Runs one job on a C library: a check, or one of its release's steps.
#
# A library's own .github/build.sh fetches this repository and runs this
# script. It reads what is particular to the library from
# .github/library.conf and .github/deps.txt, and treats every library alike.
#
# @usage
#   scripts/run.sh <library folder> [job] [arguments]
#
# Jobs:
#   unit-tests      check the code style, build the library and its tests
#                   into bin/, run the tests and the README's examples, and
#                   compare what these print with the README, and check the
#                   license; the default
#   sanitizers      run the tests under gcc's address, leak and
#                   undefined-behavior sanitizers, and then with clang's
#                   check for undefined behavior
#   thread-sanitizer
#                   look for two threads that use the same memory at once, when
#                   library.conf sets THREADS="yes"
#   valgrind        run the tests under Valgrind's Memcheck
#   analyzer        compile the library and its tests with gcc's analyzer
#   linters         look at the library and its tests with clang-tidy and cppcheck
#   coverage        measure which lines and branches the tests run, and compare
#                   the others with .github/coverage.txt, and the result with
#                   the badges; "coverage write" writes the list and the badges
#   run <script>    run a script of the library in .github/, with the compiler, the
#                   flags and the pinned libraries of the unit tests
#   install         copy the built library, its headers and its license into $PREFIX
#   attach <tag>    attach the built release files and the license to a GitHub release
#
# Environment:
#   MARCH           the CPU to build for: by default this machine's own for the
#                   unit tests and for "run", and x86-64-v2 for the other checks; CI sets
#                   x86-64-v2 for all
#   CC              the compiler; gcc by default. The coverage check reads its
#                   counts with the gcov of the same name, gcov-14 for gcc-14
#   MEMORY_LIMIT    the memory that a program of the tests, or an example of the
#                   README, may take, in GB; 12 by default
#   TEST_SECONDS    the time one program of the tests may take; 600 by default
#   EXAMPLE_SECONDS the time one example of the README may take; 60 by default
#   DEV_PREFIX      a folder that holds the pinned libraries already, in lib/
#                   and include/; without it each pin is built from source
#   GH_TOKEN        the token that reads the private pins, and that attaches
#                   the release files
#   OWN_TOKEN       a token that reads the library itself, to compare its headers with those of
#                   the last release; without it, GH_TOKEN does it. GitHub's job has one
#   PREFIX          where the install job copies to; /usr/local by default

# The library's folder and the job.
PROJECT_PATH=$(readlink -f "$1");
JOB=${2:-unit-tests};
JOB_ARGUMENT=${3:-};

# The CPU to build for. The other checks don't use this machine's own:
# Valgrind stops at an instruction it doesn't know, and a new CPU has some.
if [ "$JOB" = 'unit-tests' ] || [ "$JOB" = 'run' ]; then
  MARCH=${MARCH:-native};
else
  MARCH=${MARCH:-x86-64-v2};
fi;

# Find this script's folder, and load the functions.
script_path=$(readlink -f "$0");
SCRIPTS_PATH=$(dirname "$script_path");
source "$SCRIPTS_PATH/helper.sh";
if [ $? -ne 0 ]; then
  echo "Error: cannot load helper.sh." >&2;
  exit 1;
fi;
cd "$PROJECT_PATH" || exit 1;

# The pins and library.conf decide what the compiler finds, not the machine.
unset CPATH C_INCLUDE_PATH LIBRARY_PATH LD_LIBRARY_PATH;

# Read the library's settings, and check that its files name one version.
check_limits;
read_settings "$PROJECT_PATH/.github/library.conf";
check_versions "$PROJECT_PATH/.github";
check_next_pins "$PROJECT_PATH/.github/deps.txt";

# Leave out a check the library does not pass yet, and say so.
for skipped_check in $SKIPPED_CHECKS; do
  if [ "$JOB" = "$skipped_check" ]; then
    echo "$NAME: $JOB SKIPPED: library.conf names it in SKIPPED_CHECKS.";
    exit 0;
  fi;
done;

# The log says which compiler ran.
"$COMPILER" --version | head -n 1;

case "$JOB" in
  unit-tests) run_unit_tests ;;
  sanitizers) run_sanitizers ;;
  thread-sanitizer) run_thread_sanitizer ;;
  valgrind) run_valgrind ;;
  analyzer) run_analyzer ;;
  linters) run_linters ;;
  coverage) run_coverage "$JOB_ARGUMENT" ;;
  run) run_library_script "${@:3}" ;;
  install) install_library "${PREFIX:-/usr/local}" ;;
  attach) attach_release_files "$JOB_ARGUMENT" ;;
  *) fail "unknown job \"$JOB\": use unit-tests, sanitizers, thread-sanitizer, valgrind, analyzer, linters, coverage, run, install or attach." ;;
esac;
echo "$NAME: $JOB passed.";
