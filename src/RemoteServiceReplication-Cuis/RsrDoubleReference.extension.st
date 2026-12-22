Extension { #name : 'RsrDoubleReference' }

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDoubleReference >> convertBytes: bytes [

	^bytes
		float64At: 1
		bigEndian: true
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDoubleReference class >> convertToBytes: aFloat [

	| bytes |
	bytes := ByteArray new: 8.
	bytes
		float64At: 1
		put: aFloat
		bigEndian: true.
	^bytes
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDoubleReference class >> infinity [

	^Float infinity
]

{ #category : '*RemoteServiceReplication-Cuis' }
RsrDoubleReference class >> nan [

	^Float nan
]
