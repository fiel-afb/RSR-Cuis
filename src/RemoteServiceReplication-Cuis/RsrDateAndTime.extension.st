Extension { #name : 'RsrDateAndTime' }

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDateAndTime class >> fromMicroseconds: anInteger [

	^self posixEpoch + (Duration seconds: anInteger / 1000000)
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDateAndTime class >> microsecondsSinceEpoch: aDateAndTime [

	| seconds |
	seconds := (aDateAndTime - self posixEpoch) totalNanoSeconds // 1000000000.
	^seconds * 1000000 + (aDateAndTime nanoSecond / 1000) rounded
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDateAndTime class >> now [

	^DateAndTime now
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDateAndTime class >> posixEpoch [

	^DateAndTime unixEpoch
]
