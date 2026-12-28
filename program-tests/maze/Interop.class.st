"
I pass each call to one of a world's functions to the engine, and answer the engine's reply.
"
Class {
	#name : #Interop,
	#superclass : #Object,
	#classVars : [
		'Calls',
		'LastWritten',
		'Lock',
		'Replies',
		'Stdout',
		'StdoutLine'
	],
	#category : #Interop
}

{ #category : #private }
Interop class >> callerLine [
	"The program is main.st, compiled as one DoIt method that holds its own source.
	The line is that of the innermost statement of the program that is running."

	| context source |
	context := thisContext sender.
	[ context isNil or: [ context home method isDoIt ] ] whileFalse: [ context := context sender ].
	context ifNil: [ ^ 0 ].
	source := context home method sourceCode.
	^ ((source first: (context sourceNodeExecuted start - 1 min: source size)) occurrencesOf: Character lf) + 1
]

{ #category : #calling }
Interop class >> exec: function [

	^ self exec: function withArguments: #(  )
]

{ #category : #calling }
Interop class >> exec: function withArguments: arguments [

	| line |
	line := self callerLine.
	^ (Lock ifNil: [ Lock := Mutex new ]) critical: [
		  Calls ifNil: [ self openPipes ].
		  self request: function line: line arguments: arguments ]
]

{ #category : #events }
Interop class >> event: fields [
	"Sends an event from the test runner, such as @line_started, which gets no reply.
	Events wait in the pipe's buffer until the next call or flush, so a long loop doesn't write each one on its own."

	(Lock ifNil: [ Lock := Mutex new ]) critical: [
		Calls ifNil: [ self openPipes ].
		self sendStdout.
		self write: fields ]
]

{ #category : #events }
Interop class >> flush [
	"Sends what is waiting in the buffer. The test runner calls this before the program ends."

	(Lock ifNil: [ Lock := Mutex new ]) critical: [
		Calls ifNil: [ ^ self ].
		self sendStdout.
		Calls flush ]
]

{ #category : #events }
Interop class >> stdout: text line: line [
	"Sends what the program printed on a line as one @stdout_written.
	The text waits until it ends a line, the program prints on another line, or another event or call is sent."

	(Lock ifNil: [ Lock := Mutex new ]) critical: [
		Calls ifNil: [ self openPipes ].
		(Stdout notNil and: [ StdoutLine ~= line ]) ifTrue: [ self sendStdout ].
		Stdout ifNil: [
			Stdout := WriteStream on: String new.
			StdoutLine := line ].
		Stdout nextPutAll: text.
		(text includes: Character lf) ifTrue: [ self sendStdout ] ]
]

{ #category : #private }
Interop class >> escape: field [
	"Inside a field, a tab is written \t, a new line \n, a carriage return \r and a backslash \\."

	^ String streamContents: [ :stream |
		  (field ifNil: [ '' ]) asString do: [ :character |
			  character = $\ ifTrue: [ stream nextPutAll: '\\' ] ifFalse: [
				  character = Character tab ifTrue: [ stream nextPutAll: '\t' ] ifFalse: [
					  character = Character lf ifTrue: [ stream nextPutAll: '\n' ] ifFalse: [
						  character = Character cr
							  ifTrue: [ stream nextPutAll: '\r' ]
							  ifFalse: [ stream nextPut: character ] ] ] ] ] ]
]

{ #category : #private }
Interop class >> openPipes [
	"Loading this class runs no code, because the build loads it too.
	So the first call opens the pipes and sends program_started."

	Calls := (File named: (Smalltalk os environment at: 'INTEROP_CALLS')) writeStream.
	Replies := (File named: (Smalltalk os environment at: 'INTEROP_REPLIES')) readStream.
	self request: 'program_started' line: 0 arguments: #(  )
]

{ #category : #private }
Interop class >> readLine [
	"One byte at a time, because a larger read from a pipe waits until the pipe closes."

	| bytes byte |
	bytes := ByteArray new writeStream.
	[ (byte := Replies next) isNil or: [ byte = 10 ] ] whileFalse: [ bytes nextPut: byte ].
	^ bytes contents utf8Decoded
]

{ #category : #private }
Interop class >> request: function line: line arguments: arguments [

	| call reply tab |
	self sendStdout.
	call := String streamContents: [ :stream |
		        stream << function << String tab << line printString.
		        arguments do: [ :each | stream << String tab << (self text: each) ].
		        stream lf ].
	Calls nextPutAll: call utf8Encoded; flush.
	LastWritten := call.
	reply := self readLine.
	tab := reply indexOf: Character tab.
	(reply beginsWith: 'ok') ifTrue: [ ^ tab = 0 ifTrue: [ '' ] ifFalse: [ reply allButFirst: tab ] ].
	self stop: ((reply beginsWith: 'done') ifTrue: [ 0 ] ifFalse: [ 1 ])
]

{ #category : #private }
Interop class >> sendStdout [

	Stdout ifNil: [ ^ self ].
	self write: { '@stdout_written'. StdoutLine. Stdout contents }.
	Stdout := nil
]

{ #category : #private }
Interop class >> stop: code [
	"The exit primitive ends the VM at once, so no handler or ensure: block in the program runs."

	Transcript flush.
	Stdio stdout flush.
	Stdio stderr flush.
	Smalltalk exit: code
]

{ #category : #private }
Interop class >> text: value [

	^ value isString ifTrue: [ value ] ifFalse: [ value printString ]
]

{ #category : #private }
Interop class >> write: fields [

	| event |
	event := String streamContents: [ :stream |
		         fields do: [ :each | stream nextPutAll: (self escape: each) ] separatedBy: [ stream tab ].
		         stream lf ].
	"A line that starts again with nothing sent since, such as a loop's condition on the loop's own line, is sent once."
	(event = LastWritten and: [ fields first = '@line_started' ]) ifTrue: [ ^ self ].
	Calls nextPutAll: event utf8Encoded.
	LastWritten := event
]
