Extension { #name : 'RsrProcessModel' }

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> current [
	^ SessionTemps current
		at: self keyForCurrent
		ifAbsent: [ self resetCurrent ]
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> current: concurrency [
	^ SessionTemps current at: self keyForCurrent put: concurrency
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> keyForCurrent [
	^ #'RsrCurrentProcessModel'
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> resetCurrent [
	^ self current: self new
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> resume: anUnhandledException with: aValue [
	"Platform seam: return aValue from the user code's original #signal. On this platform the wrapper's #resume: does it (the behaviour RsrSendMessage>>perform:answerUsing: had before the seam)."

	^anUnhandledException resume: aValue
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel class >> unhandledExceptionClass [
	"Return the class which signals that an unhandled exception has been signaled."

	^RsrUnhandledException
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel >> configureUnhandleExceptionProtection [

	Processor activeProcess
		breakpointLevel: 1;
		debugActionBlock:
			[:ex |
			({ClientForwarderSend. Halt. RsrUnhandledException.} includes: ex class)
				ifTrue: [ex _signalGciError]
				ifFalse: [RsrUnhandledException signal: ex]].
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel >> currentStackDump [

	^GsProcess stackReportToLevel: 1000
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel >> fork: aBlock
at: aPriority
named: aString [

	^[self renameProcess: aString.
	aBlock value] forkAt: aPriority
]

{ #category : '*remoteservicereplication-gemstone' }
RsrProcessModel >> fork: aBlock
named: aString [

	^[self renameProcess: aString.
	aBlock value] fork
]
