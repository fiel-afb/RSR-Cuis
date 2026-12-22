Extension { #name : 'RsrProcessModel' }

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel >> configureUnhandleExceptionProtection [
	"There is not special configuration necessary to ensure an appropriate UnhandledException hook."

	^nil
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel class >> current [

	^current ifNil: [self resetCurrent]
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel class >> current: concurrency [

	current := concurrency
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel >> currentStackDump [

	| stream context |
	stream := WriteStream on: (String new: 128).
	context := thisContext.
	[context isNil]
		whileFalse:
			[stream
				print: context;
				lf.
			context := context sender].
	^stream contents
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel >> fork: aBlock
at: aPriority
named: aString [

	^[self renameProcess: aString.
	aBlock value] forkAt: aPriority
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel >> fork: aBlock
named: aString [

	^[self renameProcess: aString.
	aBlock value] fork
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel class >> resetCurrent [

	^current := self new
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel class >> resume: anUnhandledException with: aValue [
	"Platform seam: return aValue from the user code's original #signal. On this platform the wrapper's #resume: does it (the behaviour RsrSendMessage>>perform:answerUsing: had before the seam)."

	^anUnhandledException resume: aValue
]

{ #category : '*RemoteServiceReplication-Pharo-12' }
RsrProcessModel class >> unhandledExceptionClass [
	"Returns the Pharo UnhandledError class since this will be signaled automatically by the Exception mechanism. We don't need to use RsrUnhandledException."

	^UnhandledError
]
