| program |
program := Smalltalk globals at: #Program.
WorldsTranscript install.
[ program valueWithReceiver: nil arguments: #(  ) ]
	on: Error , Halt
	do: [ :error |
		| context source line |
		context := error signalerContext.
		[ context isNil or: [ context home method == program ] ] whileFalse: [ context := context sender ].
		line := context ifNil: [ 0 ] ifNotNil: [
			source := program sourceCode.
			((source first: (context sourceNodeExecuted start - 1 min: source size)) occurrencesOf: Character lf) + 1 ].
		WorldsEvents flush.
		Transcript flush.
		Stdio stdout flush.
		Stdio stderr << 'main.st:' << line printString << ': ' << error description; lf; flush.
		Smalltalk exit: 1 ].
WorldsEvents flush.
Transcript flush.
Stdio stdout flush.
Smalltalk exit: 0
