#!/bin/bash
#
# @file build.sh
# @brief Checks this repository, under the name every C library's build has.
#
# @usage
#   .github/build.sh
#
# Copyright 2026 Adrián Morelos
# SPDX-License-Identifier: Apache-2.0

# Find the repository's folder, and run the self-test.
script_path=$(readlink -f "$0");
github_path=$(dirname "$script_path");
exec "$github_path/../tests/self-test.sh";
