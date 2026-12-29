| folder runnerFolder source line column fail program traced |
folder := FileSystem workingDirectory.
runnerFolder := (Smalltalk os environment at: 'RUNNER_PROGRAM_DIR') asFileReference.
(MCSnapshot fromDefinitions: (((folder filesMatching: '*.class.st') , (runnerFolder filesMatching: '*.class.st')) flatCollect: [ :file |
	TonelParser parseString: file contents ])) install.
source := (folder / 'main.st') contents.
line := [ :position |
	((source first: (position - 1 min: source size)) occurrencesOf: Character lf) + 1 ].
column := [ :position | | start |
	start := (source first: (position - 1 min: source size)) lastIndexOf: Character lf.
	position - start ].
"The error goes to the error output, and as @error_raised to .worlds-build-events, which build-program.sh sends on."
fail := [ :kind :position :message | | raw |
	raw := 'main.st:' , (line value: position) printString , ': ' , message.
	Stdio stderr << raw; lf; flush.
	(folder / '.worlds-build-events') writeStreamDo: [ :stream |
		stream nextPutAll: ((Smalltalk globals at: #WorldsEvents) encode: {
			'@error_raised'. kind. line value: position. ''. message.
			'file'. 'main.st'. 'start_column'. column value: position. 'raw'. raw }) ].
	Smalltalk exit: 1 ].
program := [
	Smalltalk compiler
		source: source;
		noPattern: true;
		compile ]
	on: SyntaxErrorNotification , OCUndeclaredVariableWarning
	do: [ :problem |
		(problem isKindOf: SyntaxErrorNotification) ifTrue: [
			fail value: 'syntax' value: problem location value: problem errorMessage ].
		problem node name first isUppercase ifTrue: [
			fail value: 'compile' value: problem node start value: 'Unknown name ' , problem node name ].
		problem resume: problem declareUndefined ].

"The program compiled, so it is compiled again with calls to WorldsLines added.
If that fails, the plain program is kept, and the run doesn't announce executed lines."
traced := [
	[ Smalltalk compiler
		source: source;
		noPattern: true;
		addParsePlugin: (Smalltalk globals at: #WorldsLinesPlugin);
		compile ]
		on: OCUndeclaredVariableWarning
		do: [ :problem | problem resume: problem declareUndefined ] ]
	on: Error , SyntaxErrorNotification
	do: [ :problem | problem return: nil ].
(folder / '.worlds-traced') ensureDelete.
traced ifNotNil: [
	program := traced.
	(folder / '.worlds-traced') ensureCreateFile ].
Smalltalk globals at: #Program put: program
