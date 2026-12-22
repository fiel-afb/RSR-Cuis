# Differences from RemoteServiceReplication

What the Cuis port changed in GemTalk's RemoteServiceReplication (RSR), and why. Every change is a commit on
branch `cuis` of this fork of RSR (https://github.com/fiel-afb/RSR-Cuis), one per method, with the
reason in the message. The branch starts from upstream `main-v2` at `0f71aca` and ends at `1e1388d`;
`git diff main-v2..cuis` shows every change. It adds the platform package `RemoteServiceReplication-Cuis`
(`RSR-Cuis`), a copy of `RemoteServiceReplication-Pharo-13` (754677e) changed where Cuis differs, and the
platform test package `RemoteServiceReplication-Cuis-Test` (`RSR-Cuis-Test`). Tonel-Pck converts the branch into
the 6 `.pck.st` files in `cuis/pkg/`, as `cuis/tonel-pck.json` says.

Cuis-side findings are in `cuis-notes.md`.

## Changes in Base and Core

Base: 3 methods replaced (`new:`) and 2 removed (`fork:at:named:`, `fork:named:`). Core: 4 methods replaced
(2 `new:`, `analyze:`, `perform:answerUsing:`). No method is added to a Cuis kernel class.

Each touch is one of three kinds:

- A: a platform seam or an extension in the platform package. `fork:at:named:` / `fork:named:` (removed from
  Base, extension `*RSR-Cuis`; Cuis `forkAt:`/`fork` answer nil); `RsrSendMessage>>perform:answerUsing:` (one
  line: `ex resume: v` becomes `RsrProcessModel resume: ex with: v`).
- B: an external dependency. `cull:` in `RsrPromise>>notifyActions` (Core) and in
  `RsrInstrumentedServer>>evaluateAction:` (tests) stays verbatim; the selector comes from another package.
- C: a change in the source itself that runs the same on every platform. `RsrSnapshotAnalysis>>analyze:`
  (`anObject ifNil: [^self]`; `Set add: nil` is an error in Cuis); `Dictionary`/`Set`/`OrderedCollection new: n`
  (3 in Base) and `OrderedCollection new: n` (`RsrProtocolDecoderV1/V2`, Core) become `new`
  (`Collection class>>new:` is an error in Cuis, jmv 2024).

Why C and not A: upstream's platform packages never redefine a method of Base or Core (the methods of Base/Core
and those of Pharo-13 and GemStone do not intersect): a dialect difference is a seam, not an override. In Cuis,
overriding a method of another package makes the overriding package its owner (the category becomes
`*RSR-Cuis`). Why C and not B: `Set new: n` and `Set add: nil` are deliberate errors of the Cuis kernel;
supplying them would change the kernel.

### `RsrSnapshotAnalysis>>analyze:` — nil in the set of visited objects

`analyzedObjects add: anObject` receives nil when a slot of a service is nil. Pharo accepts it in silence; in a
dialect whose `Set` refuses nil, every snapshot with a nil slot breaks. The change does not depend on Cuis: nil is
immediate, there is nothing to analyze in it in any dialect, and on Pharo and GemStone the `ifNil:` only skips
useless work. No cycle goes through nil and no service hides in it; each object is still analyzed once, and a
cycle is still not an error.

The `analyzedObjects` Set (where the nil comes from) and the end of `RsrCycleDetected` come from the fix for
issues 75/76/80 (904ec96/0298677, Martin McClure).

```smalltalk
analyze: anObject
	"nil is immediate: nothing to analyze."

	anObject ifNil: [ ^ self ].
	(analyzedObjects includes: anObject) ifTrue: [ ^ self ].
	analyzedObjects add: anObject.
	^ (self referenceClassFor: anObject) analyze: anObject using: self
```

Added test in `RsrSnapshotAnalysisTest`: `testServiceWithNilInstVar` (a service with one nil slot: 1 snapshot,
1 slot, `RsrNilReference`, `isMirrored`). The 11 existing cases cover cycles and services, none a nil slot;
`testForwarding` touched it only indirectly.

### `new:` becomes `new` in five places

`RsrDictionaryReference>>resolve:` (8e7e0b9), `RsrSetReference>>resolve:`, `RsrOrderedCollectionReference>>resolve:`
(1289b4a) and `RsrProtocolDecoderV1>>decodeServiceSnapshot:` / `RsrProtocolDecoderV2>>decodeServiceSnapshot:`
(b4f16fc; current lines 6eaa445 and 38de094) create the collection they answer with `new: n`. In Cuis 7.8
`Collection class>>new:` is an error for collections that grow (`Set`, `Dictionary`, `OrderedCollection`; only
`ArrayedCollection` takes the size hint — jmv, 6/Feb/2024: "Instances of X can not be created with the #new:
message. Better call #new instead."). The original `new:` came in as an idiom, with no measurement recorded in the
commit; in the decoders the size is the number of instance variables. `new` runs the same on Pharo and GemStone and
costs nothing there: RSR does not size these collections (`n` is a capacity hint, and the collection grows anyway).
Every service snapshot with slots goes through the decoders.

Cuis's own `SqueakCompatibility` package defines `Set/Bag/OrderedCollection class>>new:` with stamp jmv 2/6/2024,
the same day the kernel started refusing `new:` ("only supported for compatibility", with a notice in the
Transcript).

No upstream commit replaces `new: n` with `new` (928 commits, all branches).

### `fork:at:named:`, `fork:named:` and `perform:answerUsing:`

See the platform seams below.

## Platform seams

The platform interface of RSR is the intersection of the dialects; RSR does not use Traits.

### `RsrProcessModel>>fork:at:named:` and `fork:named:`

Upstream, both instance methods live in `RemoteServiceReplication-Base/RsrProcessModel` and assume that
`BlockClosure>>forkAt:` / `fork` answer the new Process. Pharo, GemStone (and Dolphin, while it was supported)
agree; Cuis does not: `forkAt:`/`fork` answer nil by design (jmv, 2009). `RsrStreamChannelLoop>>start` and
`RsrInMemoryChannel>>open` keep the answer, so every connection fails on Cuis.

The port removes both methods from Base and defines them in the platform package. Precedent in RSR:
`RsrConcurrency fork:at:` first appears in 0e093c0 (2019-08-21), in `src-gs/RemoteServiceReplication-Base.gs`;
in the Pharo `src/` tree it appears in 24e3120 (2019-08-26, «Added Base package»), already in Base, because
Pharo's `forkAt:named:` has no identical counterpart in GemStone. `currentStackDump`, where the dialects
differed, was added as an extension in each platform package (b74afdf, 34dac17, 7643774, 2020-06-04).

Removed from Base (current text, verbatim):

```smalltalk
RsrProcessModel >> fork: aBlock
at: aPriority
named: aString [

	^[self renameProcess: aString.
	aBlock value] forkAt: aPriority
]
RsrProcessModel >> fork: aBlock
named: aString [

	^[self renameProcess: aString.
	aBlock value] fork
]
```

For `RemoteServiceReplication-Pharo-11/12/13` and `-GemStone` the branch adds the same two methods, verbatim, as a
`RsrProcessModel` extension in each package (300c23c; not run here — the port only exercises the Cuis package). In `RSR-Cuis`:

```smalltalk
RsrProcessModel >> fork: aBlock at: aPriority named: aString [

	^[self renameProcess: aString.
	aBlock value] newProcess
		priority: aPriority;
		resume;
		yourself
]

RsrProcessModel >> fork: aBlock named: aString [

	^[self renameProcess: aString.
	aBlock value] newProcess
		resume;
		yourself
]
```

Order of execution is unchanged: the process starts at the caller's priority; `configureCommunicationsProcess`
sets it inside the block, as before. `RsrTestingProcessModel>>fork:at:named:` (Platform-Test) still sends
`super fork:…` unchanged; it resolves to the extension, same class.

### `RsrProcessModel class>>resume:with:` — resuming user code from the debug handler

`RsrSendMessage>>perform:answerUsing:` resumes the user's code with `ex resume: debugResult` in the wrapper of
an unhandled exception (`RsrProcessModel class>>unhandledExceptionClass`). The design note `UserCodeProtection.md`
(in `design/`, deleted in 6aaeaf0, 2020-12-24): «the behavior should be implemented on each supported platform and
should conform to the behavior of GemStone's implementation». On GemStone the hook is `Process>>debugActionBlock`
(bcdb227), wrapping in `RsrUnhandledException`; on Pharo the kernel gives the semantics
(`UnhandledError>>isResumable ^exception isResumable`, `^` along the whole `defaultAction` chain). The Cuis 7.8
kernel does not (`cuis-notes.md`, items 3 and 4).

Three ways were measured:

- Extensions `*RSR-Cuis` on `UnhandledError` (`isResumable`, `resume:`): they work, but they are methods on a
  kernel class; `isResumable` was dead weight (only `Exception>>resume:` asks it, and that `resume:` did not go
  through it). Suite 353/353 without it.
- Replacing the Core line with `ex exception resume: debugResult`: Cuis 353/353, Pharo equivalent by reading the
  source, **GemStone 3.7.6 runs out of stack** (`AlmostOutOfStack`, probe on a stone with the same hook as
  upstream). Not dialect-neutral.
- **Chosen:** the Core line becomes a platform seam, `RsrProcessModel resume: ex with: debugResult`, like
  upstream's other dialect differences (`unhandledExceptionClass`, `fork:named:` e2815be): every dialect
  difference of RSR lives in `RsrProcessModel`. For GemStone and Pharo the seam is `^ex resume: v`, today's behaviour, added to the four
  platform packages by the branch (3ca6ca3; not run here); RSR-Cuis implements `^ex exception resume: v`.

```smalltalk
"RSR-Core (one line replaced)"
ifTrue: [[RsrProcessModel resume: ex with: debugResult] ensure: [aMessageSend receiver configureProcess]]

"RSR-Cuis"
RsrProcessModel class >> resume: anUnhandledException with: aValue
	^anUnhandledException exception resume: aValue   "signalContext alive under defaultAction; skips the frames without ^"
```

`testDebugHandlerNoResolutionWithResumableException` is the only test that sees the difference: with the Core line unchanged it
fails on Cuis; with the seam, RSR-Test 353/353 and Platform-Test 18/18.
For GemStone and Pharo-11/12/13 the seam is `^anUnhandledException resume: aValue`: a seam, not a change of
semantics (the GemStone probe showed that the Cuis implementation would not work there). Those extensions are in
the branch and were not run here.

### Other dialect differences, in the platform package

As upstream, the platform package (RSR-Cuis, derived from Pharo-13) holds the dialect differences:

- `RsrReference class>>referenceClassFor:` — `ByteSymbol/WideSymbol/ByteString/WideString` (undeclared in Cuis)
  become `Symbol/UnicodeSymbol/String/UnicodeString`.
- `RsrCharacterArrayReference` — `utf8Encoded`/`utf8Decoded` become `asUtf8Bytes` / `CharacterSequence fromUtf8Bytes:`.
- `RsrDoubleReference` — `doubleAt:(put:)bigEndian:` becomes `float64At:(put:)bigEndian:`.
- `RsrDateAndTime class>>fromMicroseconds:` / `microsecondsSinceEpoch:` — no `asSeconds` or `fromSeconds:offset:`
  in Cuis; `posixEpoch` + `Duration`, `totalNanoSeconds // 1e9`.
- `RsrSocket` — `bindAddress:port:`, `accept`, `connectToHost:port:`, `port`, `listen:`, `close`, `initialize`
  (see `cuis-notes.md` for the Cuis side of `close`, `port` and `SO_REUSEADDR`).
- `RsrGarbageCollector class>>maximumReclamation` — `waitTimeoutMilliseconds:` becomes `waitTimeoutMSecs:`.
  Pharo-11 keeps `waitTimeoutMSecs:` (bded5d7); here Cuis matches Pharo-11.
- `RsrInstruments` — see below.
- `RsrProcessModel` — `fork:at:named:`, `fork:named:`, `resume:with:` (above).

## Test-suite portability

Upstream's contract: `tests/expectedTestResults.json` = 378 tests, 0 failures, 0 errors (GemStone 3.7.3.1),
green on each supported platform. Four test changes make the suite green on Cuis without changing what each test
proves:

1. `RsrTestCase>>deny:equals:` (RemoteServiceReplication-Platform-Test) — added, like
   `assert:identicalTo:`/`deny:identicalTo:` (4b94fd4, 2019-08-15, «Added assertion selectors used for identity to
   RsrTestCase (as GemStone needs them.)»). Cuis's SUnit has no `deny:equals:`. It makes
   `testReturnAlsoUpdatesLocalService` (×3) pass without touching the test.
   ```smalltalk
   deny: anObject
   equals: bObject

   	self deny: anObject = bObject
   ```
2. `RsrMessageSendingTest>>testReturnArgument` — the date assertion used `DateAndTime>>asSeconds` (Pharo API). It
   now uses RSR's own portable measure, `RsrDateAndTime microsecondsSinceEpoch:` (seam from f724964, 2019-08-21,
   one day before the test was written with `asSeconds` in 92a5a64):
   ```smalltalk
   	self
   		assert: (RsrDateAndTime microsecondsSinceEpoch: dt)
   		equals: (RsrDateAndTime microsecondsSinceEpoch: response).
   ```
3. `RsrSpeciesEquality>>testSet` — `Set withAll: self basicExamples` contained `nil`; Cuis refuses nil in a Set
   («Sets cannot meaningfully contain nil»). nil stays in `basicExamples` (covered by Array/OrderedCollection/
   Dictionary) and is verified on its own; only the Set filters it, with the `assumption:` marker RsrTestCase
   already has:
   ```smalltalk
   	self assumption: 'nil in a Set is not portable (Cuis Sets cannot hold nil); nil is verified on its own and inside Arrays.'.
   	self
   		verify: Set new;
   		verify: (Set withAll: (self basicExamples reject: [:each | each isNil]))
   ```
4. `RsrProtocolCodecTest>>testSet` — `Set with: true with: nil` becomes `Set with: true with: false` (the test proves
   two immediates in a Set; nil has its own case), with `assumption:`; the `hack:` comment about the order of
   hashed collections stays.

With these four and the `resume:` seam above, RSR-Test is 353/353 and Platform-Test 18/18.

### `RsrSpeciesEquality>>testString` — an accented Latin-1 string

```smalltalk
testString

	self
		verify: '';
		verify: 'string';
		verify: self latin1String
```

The contract of `verify:` is `=`, not identity of class. On GemStone `referenceClassFor:` already maps nine text
species (Symbol, DoubleByteSymbol, QuadByteSymbol, String, Unicode7/16/32, DoubleByteString, QuadByteString) to
two References, and `decodeFromUTF8ToString` answers the narrowest species that fits: the species can change on
the way back by design. No case covered accented Latin-1 text, which is the case where the species changes
(String → DoubleByteString on GemStone; String → UnicodeString on Cuis).

### `unicodeString` and `latin1String` as platform fixtures

`RsrSpeciesEquality>>unicodeString` uses `String with: $a with: (Character codePoint: 16r8349) with: …`: it
assumes that `String` takes any code point (Pharo promotes to WideString). In Cuis, `String` is Latin-1 and text
beyond that is a `UnicodeString`. RSR-Test keeps upstream's method; the Cuis fixture is an extension in
`RemoteServiceReplication-Cuis-Test` (1abce2f). `latin1String`, which `testString` needs on every platform, is
defined in `RemoteServiceReplication-Test` itself, dialect-neutral (af0d9b8):

```smalltalk
"RemoteServiceReplication-Test (upstream, unchanged)"
unicodeString
	^String with: $a with: (Character codePoint: 16r8349) with: (Character codePoint: 16r10E60)

"*RemoteServiceReplication-Cuis-Test"
unicodeString
	^UnicodeString with: $a with: (Character codePoint: 16r8349) with: (Character codePoint: 16r10E60)

"RemoteServiceReplication-Test (added, dialect-neutral)"
latin1String
	^(String new: 4) at: 1 put: $c; at: 2 put: $a; at: 3 put: $f; at: 4 put: (Character codePoint: 16rE9); yourself
```

`RemoteServiceReplication-Cuis-Test` mirrors `-GemStone-Test`; upstream has no precedent for a platform test
package overriding a `-Test` method — `unicodeString` is the one case, kept so that `-Test` stays verbatim.
RSR-Cuis-Test therefore loads after RSR-Test; its `unicodeString` replaces upstream's.

`latin1String` is built character by character (`String new: 4` + `at:put:`) so as not to depend on the encoding
of the file; `testString` therefore runs the same on every platform. `testUnicodeSymbol` (`self unicodeString asSymbol`) follows the fixture: on Cuis it gives
a `UnicodeSymbol`, which `referenceClassFor:` already maps to `RsrSymbolReference`.

## Findings at upstream HEAD, independent of Cuis

### `RsrInstruments>>instrument:label:` refers to a removed class

In the three Pharo packages (11/12/13), `RsrInstruments>>instrument:label:` refers to `RsrDateAndTimeSpecies`, a
class removed in 039cbbb (2020-09-08, «Removed references to RsrDateAndTimeSpecies…»). In that commit the other 8
files were changed to `RsrDateAndTime now`; the Pharo platform package was left out and copied verbatim into
Pharo-11, Pharo-12 and Pharo-13 (2024-25). The same replacement:

```smalltalk
show: RsrDateAndTime now printString, ': ', aString asString, ' took (', time asString, ') ms.'
```

`RsrInstruments`/`RsrScientist` have had no sender outside themselves since 949bc6e (2019-08-26, «Removed old
testing/loading code»); the last uses were in dcbc7e3 (2019-07-23, «Instrumented calls to get files/directories on
server»). The class went through the platform split and three copies for Pharo without running once, which is why
the reference above never failed. (0845a63 removed Dolphin.) RSR-Cuis keeps the class: `profile:label:` /
`profile:label:if:` are a no-op (`^aBlock value`, as GemStone's `RsrScientist`; Cuis has no `TimeProfiler`), and
the reference is fixed, so `Undeclared` is empty at the end of the load.

### `ifDolphin:` residue

`ifDolphin:` has been a no-op since 0845a63; it remains in `RsrEnvironment`, `RsrUnhandledException` and
`RsrCommandSink`. The platform packages at HEAD are GemStone and Pharo-11/12/13; Dolphin was removed in 0845a63.

## External dependencies and load order

### Announcements

50dc50a («Added Announcements», after GemTalk/Sparkle#51): RSR-Base only defines `RsrAnnouncement < Announcement`,
and Core sends `Announcer new` / `announce:` / `when:send:to:`; the platform provides Announcements. On Cuis that is
the package `Announcements`: `Announcer`/`Announcement` with Pharo's names over the kernel's `when:send:to:` /
`triggerEvent:with:` (`ActiveModel`). `RSR-Base` declares `requires: 'Announcements'`; Base and Core stay verbatim
there (`Announcement subclass:`, `Announcer new`). The platform package has no `RsrAnnouncer`.

### `cull:`

RSR sends `cull:` in four places (`RsrPromise>>notifyActions` in Core, `RsrRegistryEntry`/`RsrGarbageCollector`
in Pharo-13, `RsrInstrumentedServer` in the tests). `cull:` came into Core in f84398f (2024-10-24, issue 145).
Cuis does not have the selector (it has `valueWithPossibleArgument:`, jmv 2010). The four stay verbatim; the
selector comes from Cuis's own `SqueakCompatibility.pck.st` (Cuis-Smalltalk-Dev, `CompatibilityPackages/`, commit
`f634172` — the last with a header Cuis 7.8 reads; or from `BlockClosure>>cull:`, stamp
`bp 11/29/2014 17:29`, copied verbatim out of it into a package of your own), loaded before RSR-Base. The whole
package, measured: it defines `ByteString < String`, `Model`, `SmalltalkImage`, `FileDirectory` and 33 more globals
(37 in all), puts 49 methods in 23 Cuis classes and overrides the kernel's `Character class>>value:`. With the whole
package loaded as the `cull:` provider (Cuis 7.8, Windows), RSR-Platform-Test is 18/18 and RSR-Test 353/353, with no
notice in the Transcript.

### Other upstream packages

The Examples package uses `OpalCompiler` (Pharo only; `RsrEvaluationServer`).

### Load order

Network-Kernel → Announcements → SqueakCompatibility (or your own `cull:` package) → RSR-Base → RSR-Cuis → RSR-Core
→ RSR-Platform-Test → RSR-Test → RSR-Cuis-Test.

This is the order of `BaselineOfRemoteServiceReplication` (Base → platform → Core). The reverse (Base → Core →
platform) does not load: Core subclasses `RsrAbstractService` and extends `RsrForwarder`/`RsrSocket`, all from
the platform package.
