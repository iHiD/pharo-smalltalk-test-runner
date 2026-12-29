#!/usr/bin/env sh

# Synopsis:
# Run a program that build-program.sh has built.

# Arguments:
# $1: path to the folder that holds program.image

# Output:
# The program's own output, and its exit code.
# The INTEROP_CALLS and INTEROP_REPLIES variables pass through to the program.

# Example:
# ./bin/run-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/run-program.sh path/to/program/folder/"
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
# The build leaves .worlds-traced when the program it built traces its lines.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    features='tests.results_per_test programs.stdout programs.structured_errors programs.stdout_per_line'
    if [ -f "$1/.worlds-traced" ]; then
        features="${features} programs.executed_lines"
    fi
    # shellcheck disable=SC2086
    printf '@launched%s\n' "$(printf '\t%s' ${features})" >&9
fi

bin_dir=$(dirname "$(realpath "$0")")

cd "$1" || exit 1

if [ ! -f program.image ]; then
    echo "$1 has no program.image. Run bin/build-program.sh first." >&2
    exit 1
fi

exec pharo-vm program.image st --quit "${bin_dir}/run-program.st"
