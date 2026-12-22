Extension { #name : 'RsrSpeciesEquality' }

{ #category : '*RemoteServiceReplication-Cuis-Test' }
RsrSpeciesEquality >> unicodeString [
	"Platform fixture: a text with code points beyond Latin-1. Cuis keeps those in UnicodeString, not String."

	^UnicodeString
		with: $a
		with: (Character codePoint: 16r8349)
		with: (Character codePoint: 16r10E60)
]
