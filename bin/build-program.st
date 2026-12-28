| folder runnerFolder source line fail program traced |
folder := FileSystem workingDirectory.
runnerFolder := (Smalltalk os environment at: 'RUNNER_PROGRAM_DIR') asFileReference.
(MCSnapshot fromDefinitions: (((folder filesMatching: '*.class.st') , (runnerFolder filesMatching: '*.class.st')) flatCollect: [ :file |
	TonelParser parseString: file contents ])) install.
source := (folder / 'main.st') contents.
line := [ :position |
	((source first: (position - 1 min: source size)) occurrencesOf: Character lf) + 1 ].
fail := [ :position :message |
	Stdio stderr << 'main.st:' << (line value: position) printString << ': ' << message; lf; flush.
	Smalltalk exit: 1 ].
program := [
	Smalltalk compiler
		source: source;
		noPattern: true;
		compile ]
	on: SyntaxErrorNotification , OCUndeclaredVariableWarning
	do: [ :problem |
		(problem isKindOf: SyntaxErrorNotification) ifTrue: [
			fail value: problem location value: problem errorMessage ].
		problem node name first isUppercase ifTrue: [
			fail value: problem node start value: 'Unknown name ' , problem node name ].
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
