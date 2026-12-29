# Exercism's Pharo Smalltalk Test Runner

[![Build & Unit tests](https://github.com/exercism/pharo-smalltalk-test-runner/actions/workflows/ci.yml/badge.svg)](https://github.com/exercism/pharo-smalltalk-test-runner/actions/workflows/ci.yml)

This is [Exercism's test runner](https://github.com/exercism/v3-docs/tree/master/anatomy/track-tooling/test-runners#test-runners) for the [Pharo Smalltalk track](https://exercism.org/tracks/pharo-smalltalk).  

## Prepare Pharo image for Test Runner
If you'd use test runner from scripts using Docker, there is no need to prepare Pharo image, since `bin/run-in-docker.sh` and `bin/run-tests-in-docker.sh` will prepare Pharo image for you (specified in Dockerfile).  
__BUT:__ If you want to test locally without using Docker, you should use following:
- 1st command downloads Pharo 11 (latest) including VM.  
- 2nd command installs test runner into image.  
- 3rd command runs test runner with given input parameters.  
```
curl https://get.pharo.org | bash 
./pharo Pharo.image metacello install github://exercism/pharo-smalltalk:main/releases/latest BaselineOfExercism --groups=testRunner
./pharo Pharo.image clap testExercise slug-name pathToDirWithSolution pharoOutputDirectory
```

>__Note__: Instead of `testRunner` group (2nd command above) you could load ` 'testRunnerTests` to load Test Runner project baseline with tests, in case you want to run example tests.
## Executing the Test Runner

The test runner requires 3 parameters:
- `slug-name` Exercise slug-name (name of exercise in kebap case format)
- `input directory` Path to existing directory containing the solution to be tested (one or more .st files)
- `output directory` Existing directory path for the test result output (results.json)

### Running the Test Runner locally

```bash
./bin/run.sh two-fer ~/exercises/two-fer /tmp/result
```
>__Note__: As prerequisite, you must have Pharo VM with Pharo.image (with Test Runner installed) in working directory, otherwise runner script won't able to run Pharo locally (see [how to prepare image](#prepare-pharo-image-for-test-runner)).

### Running the Test Runner from Pharo CLI
Pharo has its own command line interface to handle arguments, so you can run Test Runner directly from Pharo image using command line (same prerequisite as above):
```bash
./pharo --headless Pharo.image clap testExercise slug-name pathToDirWithSolution pharoOutputDirectory
```

### Running Test Runner in Docker

A docker container is used to run the Test Runner against submitted exercises. As prerequisite, you'd need have Docker installed on your host OS (local) environment. To build the container locally, execute the following from the repository `root` directory:

```bash
docker build --rm --no-cache --load -t exercism/pharo-smalltalk-test-runner .
```

If you want to run example exercises (in `tests` directory) you should used different build argument, in order to prepare Pharo image with sample examples/exercises:

```bash
docker build --build-arg GROUP_NAMES=testRunnerTests --rm --no-cache --load -t exercism/pharo-smalltalk-test-runner .
```

Run the test runner in the container by passing in the slug name, and absolute paths to the exercise (solution) and a writeable output directory. These directories should be mounted as volumes (see also `bin/run-in-docker.sh`):
```
docker run \
    --read-only \
    --network none \
    --mount type=bind,src=$PWD/$2,dst=/solution \
    --mount type=bind,src=$PWD/$3,dst=/output \
    exercism/pharo-smalltalk-test-runner $1 /solution/ /output/
```

## Running a program

A caller that runs one program several times builds it once, so building and running are two scripts.

A program is a folder with a `main.st` file, which holds plain Smalltalk statements, as a Playground does.
The folder can also hold classes in Tonel format, in `*.class.st` files.

`./bin/build-program.sh <program-dir>` copies the test runner's `Pharo.image` to `program.image` in that folder, loads the folder's classes into it, compiles `main.st` as one method without running it, and saves the image.
A syntax error stops the build, and the script writes it to the error output with its line, as `main.st:3: ']' expected`.
A name that starts with a capital letter and isn't a class or a global also stops the build, as `main.st:3: Unknown name Maez`.
A lower-case name that `main.st` uses without declaring it is a variable, as in a Playground.

`./bin/run-program.sh <program-dir>` starts Pharo from `program.image` and runs the compiled `main.st` once.
The caller sets `INTEROP_CALLS` and `INTEROP_REPLIES` to the paths of two named pipes before it starts the script.
The program inherits them, and its library uses them to send each call to the caller and read the reply.
The program's output and exit code are its own.
If the program stops with an error, the script writes the error to the error output with the line of `main.st` that was running, as `main.st:3: ZeroDivide`, and exits with 1.

`bin/build-program.sh` and `bin/run-program.sh` each start by sending one line on the calls pipe, which names the runner's features: `@launched`, then `tests.results_per_test` and `programs.stdout`, separated by tabs.

### Executed lines

The build loads the classes in `bin/program/` with the program's own, and then compiles `main.st` a second time with `WorldsLinesPlugin` as a parse plugin.
The compiler hands the plugin the parsed program before it binds any names, and the plugin adds calls to `WorldsLines` to the tree.
Every node of the student's code keeps its place in `main.st`, so world calls and errors still name the right line.
If that second compile works, the image holds the traced program and the build leaves `.worlds-traced` in the folder.
`bin/run-program.sh` then adds `programs.executed_lines` to `@launched`.

- The program sends `@line_started` before the first statement of each line, in `main.st` and in every block, so a loop's body is sent on every pass.
- An assignment sends `@variable_changed` with the line and the value's `printString`, cut at 200 characters.
- A block's arguments are sent as it starts, against its first line.
- A statement that sends a message to a variable, such as `list add: 3`, sends the variable if its `printString` has changed.
  Messages that only read their receiver, such as `printString`, `do:` and arithmetic, send nothing.
- After 10,000 lines the program sends `@lines_stopped` and carries on with no more line events.

The events go through the world's `Interop` class (`Interop event:`), so they stay in order with the program's calls.
If the program has no `Interop`, or one with no `event:`, the program sends no events.

### Structured errors

Both scripts announce `programs.structured_errors`, and send each error on the calls pipe as well as to the error output.

- A syntax error or an unknown capitalised name stops the build, which sends `@error_raised` of the kind `syntax` or `compile`, with the line, the compiler's message, `file`, `start_column` and `raw`.
  Pharo writes it to `.worlds-build-events`, and `bin/build-program.sh` passes it on after `@launched`.
- An `Error` or a `Halt` that stops the run sends `@error_raised` of the kind `runtime`, with the line, the error's class as its type and its `messageText` as its message.
- One `@error_frame_added` follows for each context of `main.st` on the stack, innermost first.
  The function is `main` for the program itself and `block in main` for a block.
  Contexts of the world's classes and of Pharo's own are left out.

The events of the run go through the world's `Interop` class (`Interop event:`), so they stay in order with the program's calls.
If the program has no `Interop`, or one with no `event:`, the run sends no events.

### Stdout per line

Both scripts announce `programs.stdout_per_line`.
The build loads the classes in `bin/program/` with the program's own, and `bin/run-program.st` puts a `WorldsTranscript` in the `Transcript` global before the program starts.

- Every `Transcript` message, such as `show:`, `print:`, `<<` and `cr`, sends its text as `@stdout_written`, in place of printing it.
- The line is the one of `main.st` that the program was running, found from the stack, so a print inside a block has the block's line.
- The world's `Interop` class joins the text printed on one line into one event, which it sends when the text ends a line, the program prints on another line, or another event or call is sent.
- Text written to `Stdio stdout` still reaches stdout, with no line.

The events go through `Interop`, so they stay in order with the program's calls.
If the program has no `Interop`, or one with no `stdout:line:`, the `Transcript` prints to stdout as before.

`./bin/run-tests-in-docker.sh` also runs `bin/run-program-tests.sh`, which builds and runs the programs in `program-tests/` with a stand-in for the caller.
