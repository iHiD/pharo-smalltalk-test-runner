| program |
program := Smalltalk globals at: #Program.
WorldsTranscript install.
[ program valueWithReceiver: nil arguments: #(  ) ]
	on: Error , Halt
	do: [ :error |
		| context line message raw |
		context := WorldsEvents programContextFrom: error signalerContext.
		line := (WorldsEvents lineOfContext: context) ifNil: [ 0 ].
		raw := 'main.st:' , line printString , ': ' , error description.
		message := error messageText.
		message isEmptyOrNil ifTrue: [ message := error description ].
		"The error, then one frame for each context of the program on the stack, innermost first."
		WorldsEvents send: { '@error_raised'. 'runtime'. line = 0 ifTrue: [ '' ] ifFalse: [ line ]. error class name. message. 'file'. 'main.st'. 'raw'. raw }.
		[ context notNil ] whileTrue: [
			(WorldsEvents lineOfContext: context) ifNotNil: [ :frameLine |
				WorldsEvents send: { '@error_frame_added'. frameLine. 'main.st'. context isBlockContext ifTrue: [ 'block in main' ] ifFalse: [ 'main' ] } ].
			context := context sender ].
		WorldsEvents flush.
		Transcript flush.
		Stdio stdout flush.
		Stdio stderr << raw; lf; flush.
		Smalltalk exit: 1 ].
WorldsEvents flush.
Transcript flush.
Stdio stdout flush.
Smalltalk exit: 0
