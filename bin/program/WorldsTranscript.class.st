"
I take the place of the Transcript while the program runs, and send what it prints to the engine as @stdout_written, with the line of main.st that printed it.
Every Transcript message, such as show:, print:, << and cr, ends in nextPutAll: or nextPut:.
The world's Interop class joins the text printed on one line into one event.
"
Class {
	#name : #WorldsTranscript,
	#superclass : #NonInteractiveTranscript,
	#category : #Worlds
}

{ #category : #installing }
WorldsTranscript class >> install [
	"If the program can send events, I become the Transcript. Otherwise it prints to stdout as before."

	WorldsEvents interop ifNil: [ ^ self ].
	(WorldsEvents interop class includesSelector: #stdout:line:) ifFalse: [ ^ self ].
	Smalltalk globals at: #Transcript put: self new
]

{ #category : #streaming }
WorldsTranscript >> flush [
	"The text waits in Interop until it ends a line or something else is sent, so a show: followed by cr is one event."
]

{ #category : #streaming }
WorldsTranscript >> nextPut: character [

	self nextPutAll: (String with: character)
]

{ #category : #streaming }
WorldsTranscript >> nextPutAll: text [

	WorldsEvents
		stdout: text asString
		line: (WorldsEvents lineOfContext: (WorldsEvents programContextFrom: thisContext))
]
