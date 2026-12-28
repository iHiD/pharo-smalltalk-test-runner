"
I send the test runner's events to the engine, through the world's Interop class, so they stay in order with the program's calls.
If the program has no Interop, or one that can't send events, I send nothing.
"
Class {
	#name : #WorldsEvents,
	#superclass : #Object,
	#category : #Worlds
}

{ #category : #sending }
WorldsEvents class >> encode: fields [
	"One event as a line of the calls pipe. Inside a field, a tab is written \t, a new line \n, a carriage return \r and a backslash \\."

	^ String streamContents: [ :stream |
		  fields
			  do: [ :field |
				  (field ifNil: [ '' ]) asString do: [ :character |
					  character = $\ ifTrue: [ stream nextPutAll: '\\' ] ifFalse: [
						  character = Character tab ifTrue: [ stream nextPutAll: '\t' ] ifFalse: [
							  character = Character lf ifTrue: [ stream nextPutAll: '\n' ] ifFalse: [
								  character = Character cr
									  ifTrue: [ stream nextPutAll: '\r' ]
									  ifFalse: [ stream nextPut: character ] ] ] ] ] ]
			  separatedBy: [ stream tab ].
		  stream lf ]
]

{ #category : #sending }
WorldsEvents class >> flush [

	self interop ifNotNil: [ :interop | interop flush ]
]

{ #category : #sending }
WorldsEvents class >> interop [
	"The world's Interop class, if the program is running with the calls pipe and Interop can send events."

	(Smalltalk os environment includesKey: 'INTEROP_CALLS') ifFalse: [ ^ nil ].
	^ Smalltalk globals
		  at: #Interop
		  ifPresent: [ :interop | (interop class includesSelector: #event:) ifTrue: [ interop ] ifFalse: [ nil ] ]
		  ifAbsent: [ nil ]
]

{ #category : #lines }
WorldsEvents class >> lineOf: position in: source [
	"The line of main.st that holds a character position."

	^ ((source first: ((position - 1 max: 0) min: source size)) occurrencesOf: Character lf) + 1
]

{ #category : #lines }
WorldsEvents class >> lineOfContext: context [
	"The line of main.st that a context of the program is running, or nil for a context of anything else."

	| program |
	program := Smalltalk globals at: #Program ifAbsent: [ ^ nil ].
	(context notNil and: [ context home method == program ]) ifFalse: [ ^ nil ].
	^ self lineOf: context sourceNodeExecuted start in: program sourceCode
]

{ #category : #lines }
WorldsEvents class >> programContextFrom: context [
	"The innermost context of the program, at or above the given one."

	| current program |
	program := Smalltalk globals at: #Program ifAbsent: [ ^ nil ].
	current := context.
	[ current isNil or: [ current home method == program ] ] whileFalse: [ current := current sender ].
	^ current
]

{ #category : #sending }
WorldsEvents class >> send: fields [

	self interop ifNotNil: [ :interop | interop event: fields ]
]

{ #category : #sending }
WorldsEvents class >> stdout: text line: line [

	self interop ifNotNil: [ :interop | interop stdout: text line: line ]
]
