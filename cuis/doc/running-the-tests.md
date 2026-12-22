# Running the tests

## Loading

Load order as in the README (Network-Kernel, Announcements, the `cull:` provider, RSR-Base, RSR-Cuis, RSR-Core,
RSR-Platform-Test, RSR-Test, RSR-Cuis-Test). Core subclasses classes of the platform package (`RsrService < RsrAbstractService`) and extends
`RsrForwarder`/`RsrSocket`; loaded before RSR-Cuis, `RsrService` is created as a subclass of `ProtoObject` and the
load of Core stops. At the end of the load `Undeclared` is `#()` (`RsrService` is there only between RSR-Cuis and
Core), and `RsrService allSuperclasses` = `RsrAbstractService Object ProtoObject`.

## The test packages

- `RSR-Platform-Test` — 18 tests: RsrClassResolverTestCase 2, RsrGarbageCollectorTestCase 1,
  RsrTestingProcessModelTestCase 3, RsrSocketTestCase 12.
- `RSR-Test` — 353 tests in 32 classes: in-memory and socket connections, services, message sending, codecs,
  species equality, stress.
- `RSR-Cuis-Test` — no tests: the platform fixtures `RsrSpeciesEquality>>unicodeString` and `latin1String`.
  Load it after RSR-Test: its `unicodeString` replaces the one of RSR-Test (a `String` with code points beyond
  Latin-1, which a Cuis `String` cannot hold), and `testString` sends `latin1String`.

## Results

```
RSR-Platform-Test    18 / 18 / 0 / 0     (run / pass / fail / error)
RSR-Test            353 / 353 / 0 / 0    (32 classes, no timeout)
  RsrInMemoryStressTest 7/7 in 735 s (concurrent tests one after the other) · SocketStress V1/V2 7/7, 105 s each
```

- Windows (Cuis 7.8, Windows x86_64 VM): Platform-Test 18/18, RSR-Test 353/353.
- Linux, Debian 12 in WSL2 (`net.ipv4.ip_nonlocal_bind=0`): Platform-Test 18/18, RSR-Test 353/353.
- Linux with `net.ipv4.ip_nonlocal_bind=1` (Debian container, Cuis 7.8, Cog VM `VMMaker.oscog-eem.3738`):
  Platform-Test 17/18 — `testInvalidBind` binds to a foreign address (1.1.1.1), which that setting allows;
  RSR-Test 353/353. In one of three runs on that host, two `RsrSocketStressTestV1` tests (`test1KBytes`, `test1MBytes`)
  errored with the VM printing `sqSocketConnectToPort: Invalid argument`; the next run passed 353/353.

Upstream's contract is `tests/expectedTestResults.json`: 378 tests, 0 failures, 0 errors (GemStone 3.7.3.1):
370 from RemoteServiceReplication-Test and -Platform-Test, which all run here, plus 8 from
RemoteServiceReplication-GemStone-Test (RsrAsyncMournHandlerTestCase 6, RsrEphemeronMourningDeadlock 1,
RsrTemplateResolverWithClassVersions 1), which is GemStone-only. The Cuis packages run those 370 plus the added
`testServiceWithNilInstVar`: 353 (RSR-Test) + 18 (Platform-Test) = 371.

## In-memory stress tests

The `concurrent*` tests of `RsrInMemoryStressTest` take 225 s each (15 threads × 15 s, one after the other).
`Smalltalk processPreemptionYields` is false and the in-memory channel answers at a higher priority
(highIO 70 / userInterrupt 50), so the test thread never blocks and the 15 threads run one after the other. They
pass, but only with a watchdog of 240 s or more. The socket stress tests do not have this (I/O blocks): 15 s each.

## Watchdog

Priorities in Cuis: userScheduling 40, userInterrupt 50, lowIO 60, highIO 70, timing 80. A watchdog must run
above 70 (`highIOPriority + 1` = 71) to see a channel that is stuck.

## Real TCP connection

Outside SUnit, an acceptor and an initiator on the loopback: protocol V2 negotiated on both ends, the channel a
`RsrBinaryStreamChannel`; a remote action registered on one side and resolved on the other with the same `_id`;
a round trip of String, Symbol, SmallInteger, Float, DateAndTime, ByteArray, Set and Dictionary, each answering `=`
to the original — except a DateAndTime created with Cuis's `DateAndTime now`, which carries a sub-µs uniqueness
counter (…001 ns) while the RSR wire is µs by design (`microsecondsSinceEpoch:` equal on both sides). Finalization
end to end: a released client + `maximumReclamation` → its SID leaves the registry in < 200 ms. Closing both ends
leaves `isOpen` false on each and frees the port for a second round in the same VM. Run one VM at a time (the
`.changes` file is locked and the ports collide).
