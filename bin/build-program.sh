#!/usr/bin/env sh

# Synopsis:
# Build a program once, so that run-program.sh can run it many times.

# Arguments:
# $1: path to the folder that holds main.st and its *.class.st files

# Output:
# Writes program.image to the folder: the test runner's Pharo image with the
# folder's classes loaded and main.st compiled.
# A syntax error is written to the error output as main.st:<line>: <message>.
# If a copy of main.st with line tracing added compiles, the image holds that
# copy, and .worlds-traced is left in the folder (see bin/program/WorldsLinesPlugin.class.st).

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/"
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\ttests.results_per_test\tprograms.stdout\n' > "${INTEROP_CALLS}"
fi

bin_dir=$(dirname "$(realpath "$0")")

cd "$1" || exit 1
cp "${bin_dir}/../Pharo.image" program.image || exit 1
RUNNER_PROGRAM_DIR="${bin_dir}/program" pharo-vm program.image st --save --quit "${bin_dir}/build-program.st"
build_exit_code=$?

# An image with no program in it is of no use to run-program.sh.
if [ "${build_exit_code}" -ne 0 ]; then
    rm program.image
fi

exit "${build_exit_code}"
