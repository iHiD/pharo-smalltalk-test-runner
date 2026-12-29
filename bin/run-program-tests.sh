#!/usr/bin/env bash

# Synopsis:
# Test bin/build-program.sh and bin/run-program.sh by building the programs in
# program-tests/ and running them with a stand-in for the caller on the other
# end of the two named pipes.

# Output:
# Outputs what differs from the expected calls, output and exit codes.

# Example:
# ./bin/run-program-tests.sh

exit_code=0
work_dir=$(mktemp -d)

# Copies a program's folder to a place the build can write to, and builds it.
# The build's events go to the file build-events.
# $1: program folder
# $2: a folder whose world files are copied in too (optional)
build_program() {
    rm -rf "${work_dir}/program"
    cp -r "$1" "${work_dir}/program"
    if [[ -n "${2:-}" ]]; then
        cp "$2"/*.class.st "${work_dir}/program/"
    fi
    INTEROP_CALLS="${work_dir}/build-events" \
        bin/build-program.sh "${work_dir}/program" > "${work_dir}/build-output" 2> "${work_dir}/build-error-output"
    build_exit_code=$?
}

# Runs the built program, records each call as name:line, and answers each one.
# The program can move twice, and the test chooses the reply to turn_left.
# $1: reply to turn_left
run_program() {
    rm -f "${work_dir}/calls" "${work_dir}/replies"
    mkfifo "${work_dir}/calls" "${work_dir}/replies"
    : > "${work_dir}/received"

    INTEROP_CALLS="${work_dir}/calls" INTEROP_REPLIES="${work_dir}/replies" \
        bin/run-program.sh "${work_dir}/program" > "${work_dir}/output" 2> "${work_dir}/error-output" &
    program=$!

    # A program that never opens the pipes would leave these opens waiting, so they run in the background.
    (
        exec 3< "${work_dir}/calls" 4> "${work_dir}/replies"
        moves=0
        while IFS=$'\t' read -r name line <&3; do
            echo "${name}:${line}" >> "${work_dir}/received"
            case "${name}" in @*) continue ;; esac
            case "${name}" in
                can_move)
                    if [[ "${moves}" -lt 2 ]]; then printf 'ok\ttrue\n' >&4; else printf 'ok\tfalse\n' >&4; fi
                    ;;
                move)
                    moves=$((moves + 1))
                    printf 'ok\n' >&4
                    ;;
                turn_left) printf '%b\n' "$1" >&4 ;;
                *) printf 'ok\n' >&4 ;;
            esac
        done
    ) &
    caller=$!

    wait "${program}"
    program_exit_code=$?
    kill "${caller}" 2> /dev/null
    wait "${caller}" 2> /dev/null
    received=$(tr '\n' ' ' < "${work_dir}/received")
    output=$(tr '\n' ' ' < "${work_dir}/output")
    error_output=$(tr '\n' ' ' < "${work_dir}/error-output")
}

check() {
    if [[ "$2" != "$3" ]]; then
        echo "$1: expected '$3', got '$2'"
        exit_code=1
    fi
}

# The maze program is traced, so its calls come with the lines it runs and the values it sets.
expected_calls="$(printf '@launched:tests.results_per_test\tprograms.stdout\tprograms.structured_errors\tprograms.stdout_per_line\tprograms.executed_lines') program_started:0 @line_started:3 $(printf '@variable_changed:3\tmoves\t0') @line_started:4 $(printf '@stdout_written:4\tStarting\\n') @line_started:5 can_move:5 @line_started:6 move:6 @line_started:7 $(printf '@variable_changed:7\tmoves\t1') @line_started:5 can_move:5 @line_started:6 move:6 @line_started:7 $(printf '@variable_changed:7\tmoves\t2') @line_started:5 can_move:5 @line_started:9 turn_left:9"

echo "maze: one build, then three runs of it"
build_program program-tests/maze
check "maze: build exit code" "${build_exit_code}" 0
check "maze: build output" "$(cat "${work_dir}/build-output")" ""
check "maze: build error output" "$(cat "${work_dir}/build-error-output")" ""
# The runs below would fail if they needed the code, because only the built image is left.
rm "${work_dir}"/program/*.st

run_program 'ok'
check "maze, ok: calls" "${received}" "${expected_calls} @line_started:10 $(printf '@stdout_written:10\tFinished after 2 moves\\n') "
check "maze, ok: output" "${output}" ""
check "maze, ok: error output" "${error_output}" ""
check "maze, ok: exit code" "${program_exit_code}" 0

run_program 'done'
check "maze, done: calls" "${received}" "${expected_calls} "
check "maze, done: output" "${output}" ""
check "maze, done: exit code" "${program_exit_code}" 0

run_program 'error\tYou walked into a wall'
check "maze, error: calls" "${received}" "${expected_calls} "
check "maze, error: output" "${output}" ""
check "maze, error: exit code" "${program_exit_code}" 1

echo "lines: a block called as a function, and messages that change a variable"
build_program program-tests/lines program-tests/maze
check "lines: build exit code" "${build_exit_code}" 0
run_program 'ok'
check "lines: calls" "${received}" "$(printf '@launched:tests.results_per_test\tprograms.stdout\tprograms.structured_errors\tprograms.stdout_per_line\tprograms.executed_lines') program_started:0 @line_started:3 $(printf '@variable_changed:3\twalk\t[ :n |\\n\\tn timesRepeat: [ Maze move ].\\n\\tn * 10 ]') @line_started:6 $(printf '@variable_changed:6\tlist\tan OrderedCollection()') @line_started:7 $(printf '@variable_changed:7\tlist\tan OrderedCollection(3 4)') @line_started:8 $(printf '@variable_changed:8\tsum\t0') $(printf '@variable_changed:8\teach\t3') @line_started:8 $(printf '@variable_changed:8\tsum\t3') $(printf '@variable_changed:8\teach\t4') $(printf '@variable_changed:8\ttotal\t7') @line_started:9 @line_started:4 $(printf '@variable_changed:4\tn\t2') @line_started:4 move:4 @line_started:4 move:4 @line_started:5 $(printf '@variable_changed:9\tsteps\t20') @line_started:10 turn_left:10 move:10 "
check "lines: exit code" "${program_exit_code}" 0

echo "line-limit: lines stop being sent after 10,000"
build_program program-tests/line-limit program-tests/maze
run_program 'ok'
check "line-limit: last calls" "$(tail -n 3 "${work_dir}/received" | tr '\n' ' ')" "$(printf '@variable_changed:4\tcount\t4999') @lines_stopped:3 move:5 "
check "line-limit: exit code" "${program_exit_code}" 0

echo "syntax-error: the build fails and names the line"
build_program program-tests/syntax-error
check "syntax-error: build exit code" "${build_exit_code}" 1
check "syntax-error: build error output" "$(cat "${work_dir}/build-error-output")" "main.st:3: ']' expected"
check "syntax-error: build events" "$(tail -n +2 "${work_dir}/build-events")" "$(printf '@error_raised\tsyntax\t3\t\t%s\tfile\tmain.st\tstart_column\t1\traw\tmain.st:3: %s' "']' expected" "']' expected")"

echo "syntax-error: a run of a program that was never built"
run_program 'ok'
check "syntax-error: run exit code" "${program_exit_code}" 1
check "syntax-error: calls" "${received}" ""

echo "unknown-name: the build fails and names the line"
build_program program-tests/unknown-name
check "unknown-name: build exit code" "${build_exit_code}" 1
check "unknown-name: build error output" "$(cat "${work_dir}/build-error-output")" "main.st:3: Unknown name Maez"
check "unknown-name: build events" "$(tail -n +2 "${work_dir}/build-events")" "$(printf '@error_raised\tcompile\t3\t\tUnknown name Maez\tfile\tmain.st\tstart_column\t1\traw\tmain.st:3: Unknown name Maez')"

echo "runtime-error: the run fails and names the line"
build_program program-tests/runtime-error program-tests/maze
check "runtime-error: build exit code" "${build_exit_code}" 0
run_program 'ok'
check "runtime-error: calls" "${received}" "$(printf '@launched:tests.results_per_test\tprograms.stdout\tprograms.structured_errors\tprograms.stdout_per_line\tprograms.executed_lines') program_started:0 @line_started:1 $(printf '@stdout_written:1\tStarting\\n') @line_started:2 @line_started:3 $(printf '@variable_changed:3\teach\t1') $(printf '@stdout_written:3\t10\\n') @line_started:3 $(printf '@variable_changed:3\teach\t0') $(printf '@error_raised:runtime\t3\tZeroDivide\tZeroDivide\tfile\tmain.st\traw\tmain.st:3: ZeroDivide') $(printf '@error_frame_added:3\tmain.st\tblock in main') $(printf '@error_frame_added:2\tmain.st\tmain') "
check "runtime-error: output" "${output}" ""
check "runtime-error: error output" "${error_output}" "main.st:3: ZeroDivide "
check "runtime-error: exit code" "${program_exit_code}" 1

if [[ ${exit_code} -eq 0 ]]; then
    echo "run-program tests passed"
fi

exit ${exit_code}
