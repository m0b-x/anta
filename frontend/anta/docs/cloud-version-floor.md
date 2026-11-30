# Cloud Version Floor — ANTA

**Status: DESIGN 2026-11-30, not built. Waits for the owner's yes on §2.
Asked for by the owner that day ("Design it first") after the security
review found no minimum app version (`cloud-multi-user-roadmap.md` §14,
issue 4). One slice in two implementer runs (§9).**

## Contents

1. What it is for, and what it is not
2. Decisions (lettered)
3. What exists today
4. The floor in the rules
5. The stamp
6. How the app learns
7. What "too old" does
8. Cases
9. Parts, in build order
10. Must not change
11. The owner's steps
12. Not built

---

## 1. What it is for, and what it is not

**For:** making every install below a given build stop talking to the cloud
and say "update ANTA", by raising one number. The case it exists for is a
bug fixed without a change to the wire format: a merge that loses edits, a
fence that fails, a share mark that is not cleared. Today such a build keeps
writing for as long as it stays installed.

**Not a security boundary.** A build number is whatever the client says it
is, and a modified client says whatever passes. What holds a hostile client
is the rules themselves and, at a public listing, App Check (P1), which says
"a genuine build of ours" where the floor says "not an old one". The floor
binds honest installs that are stale.

**Why now.** A floor binds only the builds that already carry the check.
Every install made before it can only fail with a generic error later. Today
that is two phones; after a listing it is everyone who never updated.

---

## 2. Decisions (lettered)

Taken by the lead on 2026-11-30 on the owner's "Design it first". Each names
what was not taken, so it can be overturned before the build.

- **a — The number is the pubspec's build number**, `+N`, as a Dart constant
  `kAppBuild` beside `kAppVersion`, pinned to the pubspec by the test that
  pins the version. *Not taken:* the wire version (it moves only with the
  format, which is the gap); `package_info_plus` (a new dependency and an
  asynchronous platform call for one integer the build already knows).
- **b — The floor is one constant in `firestore.rules`**, `minBuild()`,
  raised by a rules deploy. It is versioned, reviewed and tested like every
  other rule, and costs nothing per write. *Not taken:* a `config/app`
  document the rules read (one billed read per push on a quota every account
  shares, and a mistyped value in the console would refuse every push for
  everyone); Remote Config (a new product and dependency for one number).
- **c — The rules gate every write of a space document** by a stamp the
  writer must renew each time: `build`, and `buildAt` equal to the request's
  time. Every push, bind, share change and deletion mark writes that
  document in its own transaction, so a refused stamp refuses the whole
  write. *Not taken:* comparing `build` alone (the app writes the space by
  merge, so a stale build would ride on the number a newer device left
  there, §4); a stamp on every row (nothing gained over the one document);
  stamps on pairs and invites (one document, two people's builds; gated in
  the app instead, decision f).
- **d — A floor of 0 means "no floor"**: a space document with no stamp
  passes. The rules can then go live before any build stamps, and no install
  of today is refused. *Not taken:* requiring the stamp at once (a flag day
  for both phones, with the old build saying nothing useful).
- **e — The app learns by a probe**: a `get` of `floor/<kAppBuild>`, a
  document that never exists. "Not found" is yes, "denied" is no, in the
  rules file's own idiom. Asked once a day, and at once after a refused
  write and on "Sync now". *Not taken:* a readable document holding the
  number (a second source of truth beside the rules); learning only from a
  refused push (an idle old build would keep reading and never say so).
- **f — "Too old" is the existing `appOutdated` pause with a second cause.**
  Nothing new starts in the cloud: no pull, no push, no shared read, no
  bind, no new invite, no redemption. Edits wait in the outbox and go out
  after the update. *Not taken:* read-only syncing below the floor (half a
  state to explain, and a bug on the pull side is as good a reason to raise
  the floor as one on the push side).
- **g — Leaving always works below the floor**: sign out, end the pair, stop
  syncing. None of them writes a space document. *Not taken:* blocking them
  too (a person must be able to walk away from any build).
- **h — Deleting a cloud copy or the account needs the update first**, as it
  does today for a space a newer wire wrote. *Not taken:* exempting the
  deletion mark from the floor (a second path through the rules that only a
  stale build ever walks, and a stale build is the one not to trust with a
  deletion).
- **i — The verdict is the install's and belongs to the build that earned
  it**: stored in the install's preferences with `kAppBuild`, void on any
  other build, so an update needs no reset. *Not taken:* storing it per
  database (the build is the phone's, not the database's).
- **j — Push addresses and the relay are not gated.** A too-old phone can
  still be woken; its shared read then does nothing. *Not taken:* gating the
  registration (nothing it writes can hurt, and it would be a second leave
  path to get right).
- **k — The status lines keep their words**; two new sentences where a
  reason is named (§7). *Not taken:* reusing "A newer ANTA wrote to this
  cloud copy" for the floor (it would state a cause that is false).
- **l — The rules suite reads the floor from the rules file and loads a
  raised copy into the emulator for the floor's cases.** A raise then never
  edits a test. *Not taken:* a second rules file (what is tested would no
  longer be what is deployed).

---

## 3. What exists today

- **The wire ratchet.** Every push writes the space document with `schema`,
  the build's `DatabaseSchema.syncSchemaVersion` (48)
  (`FirestoreSyncWire.spaceShareOf`). The rules refuse a lower one than the
  stored (`request.resource.data.schema >= resource.data.schema`). The older
  build reads the space, finds a higher schema and pauses as
  `SyncPause.appOutdated` — "Paused — update ANTA on this device" — in four
  places of the engine (`_regainsAccess`, `_confirmSpace`, `_onSignal`, the
  pusher's `_diagnose`).
- **Shared rows** carry `wire`; a reader passes over rows of a newer one and
  the Sharing page says "Update ANTA to see everything {name} shares".
- **What that cannot do.** It moves only when the format changes. It is per
  space, and only after a newer build has pushed there: a person whose
  phones all run the old build is never told. Pairing, invites and push
  addresses carry no version at all.
- **The app's numbers.** `kAppVersion = '1.0.0'`, pinned to the pubspec by
  `test/constants/app_version_test.dart`; the build number is `+1` and is
  never read at run time.
- **A lever that works today with no build:** raising `schema` by hand on a
  space document in the console makes every build of a lower wire pause
  with "update" on that space. It stops the newest build too unless that
  one carries a higher wire, so it is a last resort, not a floor.

---

## 4. The floor in the rules

```
// The lowest build that may still write (docs/cloud-version-floor.md).
// 0 is no floor.
function minBuild() { return 0; }
```

In the space's block:

```
function meetsFloor() {
  let d = request.resource.data;
  return minBuild() == 0
      || (d.build is int && d.build >= minBuild()
          && d.buildAt == request.time);
}
```

- `validSpace()` adds `build` and `buildAt` to its `hasOnly` list, each
  type-checked when present (`int`, `timestamp`).
- `allow create` and `allow update` of the space add `&& meetsFloor()`.
- **Why `buildAt`.** The app writes the space by merge
  (`SetOptions(merge: true)` in `pushBatch` and its siblings), and the rules
  judge the merged document. A build that does not send `build` leaves the
  last writer's value in place, so a stale phone would pass on the number a
  newer phone left. `buildAt` must equal the request's time: only a writer
  that sends the stamp now can satisfy it. `lastWriteAt` cannot serve,
  since the builds of today already write it on every push.
- **The probe:**

  ```
  match /floor/{build} {
    allow get: if signedIn() && int(build) >= minBuild();
  }
  ```

  No document ever exists there. A build at or above the floor reads "not
  found"; one below is denied. Signed-in only, so nobody without an account
  can spend the project's reads on it.
- **Cost:** none per push (no `get()` in any rule); the probe is one read.
- **Rows are not stamped.** A refused space write refuses the batch whole,
  which is what the wire ratchet already rests on.

---

## 5. The stamp

- `kAppBuild` in `lib/constants/app_version.dart`: the pubspec's `+N`. The
  pin test gains its second half.
- The three shapes a space document is written in carry
  `build: kAppBuild, buildAt: <server time>`: `spaceShareOf` (every push and
  every share change), `spaceCreateOf` (bind) and `spaceMarkOf` (the
  deletion mark), all in `FirestoreSyncWire`.
- Nothing reads the two keys back; `SyncSpaceInfo` passes over them.
- `FakeSyncGateway` gains a floor that refuses as the rules do, so the
  engine's suites can drive one.
- Not a wire change: no binding's document changes, `syncSchemaVersion`
  stays, the `_wireKeys` snapshot stays.

---

## 6. How the app learns

One seam and one service, in the shape of `AuthService` and the relay's
address:

- `AppFloorSource` — `Future<bool> allows(int build)`: the probe. The
  Firestore binding answers true for "not found", false for
  `permission-denied`, and throws for anything else. A fake for the suites.
- `AppFloorService` — holds the verdict and decides when to ask. Stored in
  the install's preferences under two `SettingsKeys`: when it last asked,
  and the build found too old (absent means current). Read on another build
  the stored verdict is void (decision i).

**When it asks**

- At most once a day, at the engine's start and resume, and only for an
  account that uses the cloud: a bound database or a pair. An account that
  never bound or paired asks nothing, so an idle launch stays at what it
  costs today.
- At once, whatever the day: "Sync now"; a refused write (the pusher's
  `_diagnose`, a refused bind, a refused deletion mark).
- While the verdict is "too old": at each resume, at most hourly, so a floor
  lowered again lets the phone back in without an update.
- Never while signed out. "Could not be asked" (offline, the quota) is never
  an answer: the stored verdict stands.

---

## 7. What "too old" does

- **The engine** holds `SyncPause.appOutdated`. `_gate` reads the verdict
  before it spends a read; `_diagnose` asks before it bisects, so a refusal
  by the floor never parks a row. Nothing runs: no pull, no push, no shared
  read. The outbox keeps every edit and drains after the update.
- **The check with the app closed** reads the stored verdict first and does
  nothing when it says too old. It never asks by itself.
- **Bind, "Delete cloud copy", "Delete account"** end as
  `SyncBindFailure.appOutdated`, before anything changed, as for a newer
  wire.
- **Pairing:** creating an invite and redeeming a code are refused before
  any call, with a new `PairingError.appOutdated`.
- **Still works:** sign out, end the pair, stop syncing, and everything
  local.

**Words.** The two status lines stay ("Paused — update ANTA on this device",
"Paused — update ANTA"): they name no cause. Two new sentences, en/de/ro:

| Key | English | Where |
| --- | --- | --- |
| `syncFailedAppTooOld` | This version of ANTA can no longer sync — update the app first | bind and the two deletions, when the floor is the cause |
| `pairingErrorAppOutdated` | Update ANTA to pair | the pairing sheet |

`syncFailedAppOutdated` ("A newer ANTA wrote to this cloud copy…") stays for
the wire.

---

## 8. Cases

| # | Situation | What happens |
| --- | --- | --- |
| 1 | Floor 0, any build | Nothing changes. A space with no stamp passes. |
| 2 | Floor raised to N, build ≥ N | Nothing changes: its stamp passes, its probe reads "not found". |
| 3 | Build < N, the person edits | The push is refused; the diagnosis asks the probe and pauses: "Paused — update ANTA on this device". The edit stays queued. |
| 4 | Build < N, nothing to push | The day's probe at the next start or resume pauses it. Until then it has only read. |
| 5 | Build < N, app closed | With a stored verdict the closed-app check does nothing. With none yet it still reads once; a read harms nothing. |
| 6 | Build < N, "Sync now" | Asks at once, then pauses. |
| 7 | The person updates | The stored verdict is another build's and void; the next start asks, runs, and the queued edits go out. |
| 8 | The floor is lowered again | A paused phone asks at its next resume (hourly at most) or on "Sync now", and resumes. |
| 9 | Too old, wants to leave | Sign out, end the pair and stop syncing work. Deleting the cloud copy or the account says "update the app first" (decision h). |
| 10 | Too old, binds a database | Creating the space is refused; the bind ends with the new sentence, nothing changed. |
| 11 | Too old, pairs | The invite or the redemption is refused in the app with "Update ANTA to pair". |
| 12 | The partner's phone is too old | Her pushes stop and her phone says so. Mine shows what she last shared; it cannot know why nothing new arrives. |
| 13 | One account, two phones, one too old | Each write carries its own stamp: the old phone is refused whatever the new one wrote. |
| 14 | A build from before this slice, floor raised | Its pushes are refused and it cannot tell why: rows park, then "Paused — no access". This is why the first raise waits for both phones (§11). |
| 15 | Offline | The probe cannot be asked; the stored verdict stands; nothing could be written anyway. |
| 16 | A modified client | Claims any build and passes the floor. The rules hold it to everything else (§1). |
| 17 | A release built without raising `+N` | Indistinguishable from the one before, so a floor cannot split them. The pin test catches a constant that lags the pubspec, not a pubspec nobody raised (§11). |
| 18 | The emulator suite and a device pass | The committed floor is 0, so every saved suite runs as before. |

---

## 9. Parts, in build order

**Run 1 — the remote half.** `minBuild()`, `meetsFloor()`, the two keys in
`validSpace()`, the probe block; the rules suite's floor group (decision l:
the committed rules with the constant replaced, loaded through the
emulator's rules endpoint and restored after; the cases are 1, 2, 3, 13 and
14 of §8 plus the probe above and below the floor); `rules_probe.ps1`
alike; `kAppBuild` and its pin; the stamp in the three shapes; the fake
gateway's floor; the gateway's own suite. Then the rules deploy, floor 0,
before any phone installs the build.

**Run 2 — the app.** `AppFloorSource` and its Firestore binding,
`AppFloorService`, the two `SettingsKeys`, DI; the engine's gate and
diagnosis; the closed-app check; the bind and deletion failures; the two
pairing refusals; the two sentences in three languages; suites against the
fakes for cases 3 to 11 and 15; `sync-and-accounts.md`.

One reviewer for both runs, the gate from the lead after each, then the
saved `sync` device suite (unchanged behaviour at floor 0).

---

## 10. Must not change

- Local SQLite stays the truth: a build below the floor loses nothing, it
  waits.
- The wire: no binding's document, `syncSchemaVersion`, the `_wireKeys`
  snapshot. The ratchet (`schema >=` the stored one) and its four places in
  the engine stay as they are; the floor is beside it, not instead.
- The rules go live before the build that needs them and never break an
  installed build: at floor 0 the new rules accept every install of today.
- The verdict's keys are the install's preferences, like the relay's
  address: never in a backup, never per database.
- No new dependency, no new state-management or persistence pattern.

---

## 11. The owner's steps

1. **Every release raises `+N`** in `pubspec.yaml`, and `kAppBuild` with it
   (the pin test fails otherwise).
2. **The first raise waits** until both phones run a build of this slice or
   a later one (case 14).
3. **To raise the floor:** change the number in `minBuild()`, run the rules
   suite, deploy the rules with the usual command. Lowering it is the same
   edit.
4. **Without the machine:** Firebase console → Firestore → Rules, change the
   number, Publish; bring the file in the repository in line afterwards.
5. **The proof:** the old phone says "Paused — update ANTA on this device"
   within a day, at its next edit, or on "Sync now".

---

## 12. Not built

- A link or button to the store on the paused line (there is no listing).
- A device flow for a raised floor (a pass would have to swap the emulator's
  rules mid-suite).
- A floor per platform (Android and iOS share `+N`).
- Stamps on pairs, invites and push addresses (decisions c and j).
- A check in the release tool that `+N` was raised since the last release.
