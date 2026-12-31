# Loot History: debug coverage, fix list, 2026-12-31

13 findings: 5 block the release (2 unsafe, 3 missing) and 8 do not (7 missing, 1 noise). Every row applies to
both clients. There is no earlier bundle. The newest audit (`docs/audits/2026-12-31`) lists none of them; its rows LH-106
and LH-107 are named below. Values in the examples are invented.

## Blocking

### DC-1: Stop writing the subject of players' mail into the debug log?

- **Id:** `DEBUG:unsafe:modules/Attribution.lua:StampMail`
- **Where:** `modules/Attribution.lua:642`. **Rule:** debug-logging-§8. **Blocks the release:** yes.
- **Before:** Taking an attachment logs the sender and the full subject line: "mail-take idx=1 sender=Friend subject=<what the player typed> -> MAIL". A pasted log then carries private words.
- **After:** "[Mail] mail-take idx=1 sender=Friend -> MAIL". The subject is shown for auction house mail alone, where the client writes it and it explains the verdict.
- **How often:** Once per attachment taken. +0 lines.
- **Test:** Take a player's mail with a marked subject: the mark is nowhere in the buffer. Auction house mail still shows its subject.
- **Recommendation:** Yes. No bug report needs what a friend typed.

### DC-2: Stop the farm code building log text while logging is off?

- **Id:** `DEBUG:unsafe:modules/Farm.lua:pause`
- **Where:** `modules/Farm.lua:163`, `:169`, `:706`, `:733`, `:773`, `:864`, `:1090`, `:1100`, `:1123`, `:1127`, `:1178`; `modules/FarmAuto.lua:180`; `modules/FarmAutoNotice.lua:250`; `modules/FarmDetails.lua:1115`, `:1352`; `modules/FarmOffer.lua:288`, `:298`, `:312`, `:317`; `modules/FarmSessions.lua:268`; `modules/Sim.lua:201`, `:465`. **Rule:** debug-logging-§4. **Blocks the release:** yes.
- **Before:** 22 calls turn an id or a value into text before the farm code's own check of the logging switch. Finishing a session also works out its value a second time just for the log (modules/Farm.lua:706).
- **After:** The raw values are passed and turned into text only after the check. The lines read as they do now, such as "[Farm] pause #12 (afk)". The value on the finish line is worked out only while logging is on.
- **How often:** Once per farm session event. No change to the line counts.
- **Test:** Logging off: start, pause, resume and finish a session, open its summary and rename it; none of the listed sites builds text.
- **Recommendation:** Yes. The cost is tiny, but the rule allows none.

### DC-3: Say in the log which rows a bag, bank or gold change wrote, and why one was refused?

- **Id:** `DEBUG:missing:modules/Reconciler.lua:Write`
- **Where:** `modules/Reconciler.lua:683`, `:624`, `:840`. **Rule:** debug-logging-§8, §9. **Blocks the release:** yes.
- **Before:** Every loss, move and transfer row, and every gain that had no chat line, gives only "[Holdings] flush: 1 holder(s) changed". A change that writes no row, because of the blacklist or a recording switch, gives the same line.
- **After:** One line per scan that moved something: "[Holdings] flush: 1 holder(s) changed; rows: OUT 171276 x2 VENDOR; refused: gold -5000 (recordGold off); 1 already recorded from chat". A list is cut at ten, then "+N more".
- **How often:** The same lines as now, longer. +0 lines, and none for an unchanged scan.
- **Test:** Sell, deposit and spend with each switch and list: the line names the row or the reason. Forty changed items make one line. 100 unchanged scans make none.
- **Recommendation:** Yes. "My sale is not in the history" is the likeliest report, and the log cannot answer it today.

### DC-4: Write a line when "Forget this character" removes a character, or refuses to?

- **Id:** `DEBUG:missing:modules/Reconciler.lua:ForgetHolder`
- **Where:** `modules/Reconciler.lua:1084`, `settings/Slash.lua:80`. **Rule:** debug-logging-§8. **Blocks the release:** yes.
- **Before:** A character's holdings, daily totals and gold record are deleted with no line. A refusal (the character in play, the shared bank, a running simulation, or nothing stored) is silent too.
- **After:** "[Data] forgot Alt-Realm: holdings yes, 14 day cells" or "[Data] forget Alt-Realm refused: current".
- **How often:** Once per confirmed click. +1 line.
- **Test:** Forget a stored character, the current one and an unknown one: one line each, with the reason.
- **Recommendation:** Yes. It is the only delete of player data that leaves no line.

### DC-5: Write one summary line when the Timeline, Gold and Farm tabs recompute?

- **Id:** `DEBUG:missing:modules/Timeline.lua:Refresh`
- **Where:** `modules/Timeline.lua:307`, `modules/GoldTab.lua:520`, `modules/GoldIncome.lua:180`, `modules/GoldHistory.lua:280`, `modules/GoldInsights.lua:186`, `modules/FarmTab.lua:445`. **Rule:** debug-logging-§8, §9. **Blocks the release:** yes.
- **Before:** Opening one of these six pages logs only "tab -> Timeline". An empty page gives no reason: tracking off, no data in the range, every line hidden, or a filter.
- **After:** "[UI] timeline: item 171276, 3 lines, 30 days", "[UI] timeline: empty (ledger tracking off)", "[UI] gold history: 0 days, period 30d", "[UI] farm tab: 2 of 9 sessions (filters: char)". Written only when it differs from the last one.
- **How often:** Once per opening or change. +6 lines in the measured session, none in the steady state.
- **Test:** Open each page with data and in each empty state: one line with the reason. 100 unchanged repaints add none.
- **Recommendation:** Yes. The History, Insights and farm insights pages already do this.

## Not blocking

### DC-6: Say when a scan or other work is held for combat, for a slow bank or for its other half, and when it runs?

- **Id:** `DEBUG:missing:modules/Reconciler.lua:Flush`
- **Where:** `modules/Reconciler.lua:928`, `:482`, `:969`; `core/LifecycleSetup.lua:85`; `modules/Progress.lua:154`; `modules/Reputation.lua:234`; `core/LauncherSetup.lua:248`. **Rule:** debug-logging-§8. **Blocks the release:** no.
- **Before:** A bag change in combat, a bank still loading, a change waiting for its other half, a login scan in combat and a key-binding repair put off until combat ends all wait with no line. A repair that moves a key is silent as well.
- **After:** "[Holdings] scan held: combat", "scan held: bank loading", "change held for its other half: 171276 bags -5", "held scan ran after 12 s", "[State] key bindings: 1 moved to the client's key order".
- **How often:** One line per hold and one when it ends, never one per event. +4 lines in the measured session.
- **Test:** Hold each one with 40 events in between: two lines. A quiet pull adds none. The key repair says how many keys moved.
- **Recommendation:** Yes. Late rows are easy to take for missing ones.

### DC-7: Show the value when a list setting changes, instead of a memory address?

- **Id:** `DEBUG:missing:settings/Schema.lua:SchemaRuntime:settings.excludedSources`
- **Where:** `settings/Schema.lua:613`; rows at `settings/SchemaGeneral.lua:98`, `:143`, `settings/SchemaToasts.lua:218`, `:434`, `settings/SchemaTooltip.lua:177`, `:179`, `:181`, `:183`. **Rule:** debug-logging-§10. **Blocks the release:** no.
- **Before:** "[Set] settings.excludedSources = table: 0x5c1897a24430". Eight kinds of list setting read this way: muted sources, captured prices, each toast type's hidden sources and layouts, and four tooltip lists.
- **After:** "[Set] settings.excludedSources = MAIL", in the words `/lh get` and the diagnostics report already use, cut to 200 characters.
- **How often:** Once per change. +0 lines.
- **Test:** Write each kind: the line names its keys. Logging off builds nothing.
- **Recommendation:** Yes. The line exists but does not say what changed.

### DC-8: Add short ledger and toast sections to the diagnostics report?

- **Id:** `DEBUG:missing:diagnostics:ledger`
- **Where:** `modules/Diagnostics.lua:144`, the capture section. **Rule:** debug-logging-§14. **Blocks the release:** no.
- **Before:** The report says nothing about holdings, scans, daily totals or toasts. Its capture line covers two of the six recorders. The history section does not count kinds or directions, and the last 25 rows leave out both, so a sale and a loot read alike.
- **After:** "ledger: on, scan waiting=no, held=no, bank=closed; 6 characters, 1 partial", "toasts: 2 of 4 types on, unlocked none, test off, waiting 0", capture naming all six recorders, "history: by kind" and "by direction", and kind, direction and holder on each recent row.
- **How often:** Once per report. About +8 lines, 107 to 115 on Retail.
- **Test:** Build it with a held scan, a partial character and a toast type off, then while stood down: the lines say so and nothing is started.
- **Recommendation:** Yes. A pasted report is often all there is.

### DC-9: Say in the report which tab is open and which filters are on?

- **Id:** `DEBUG:missing:diagnostics:view`
- **Where:** `modules/Diagnostics.lua:344`, the browser section; `modules/BrowserTable.lua:964`. **Rule:** debug-logging-§8, §14. **Blocks the release:** no.
- **Before:** The report gives sort, grouping and the matched count, and the saved view's field names without values. The trace says "filters=4" without naming them, and counts the default ones.
- **After:** "browser: tab History, range 30d, filters source=VENDOR, search set" in the report, and "filters=source,search" on the [Table] line. The search text itself is left out.
- **How often:** Report +1 line. Trace +0 lines.
- **Test:** Set a source filter and a search: the report and the trace name both. With none set they say none.
- **Recommendation:** Yes. "Rows are missing" is often a filter left on.

### DC-10: Log when a first-run picker is held, shown and closed?

- **Id:** `DEBUG:missing:core/SkinSetup.lua:MaybeShowSkinPicker`
- **Where:** `core/SkinSetup.lua:523`, `:455`, `:497`; `settings/ToastPresetPicker.lua:414`, `:445`. **Rule:** debug-logging-§8. **Blocks the release:** no.
- **Before:** The skin picker and the toast preset picker are held for combat, shown and closed with no line. The skin picker turns test mode on, so the log shows "test mode on: 346 sample rows" with no cause.
- **After:** "[UI] skin picker held: combat", "[UI] skin picker shown (first run)", "[UI] skin picker closed", and the same for the toast preset picker.
- **How often:** At most three lines per picker, on a new profile or on request. +0 in a normal session.
- **Test:** Ask in combat, out of combat and by command, then close: one line each. A second ask during the hold adds none.
- **Recommendation:** Yes. It explains sample rows nobody asked for.

### DC-11: Say why a gain showed no toast?

- **Id:** `DEBUG:missing:modules/ToastFeed.lua:OnGain`
- **Where:** `modules/ToastFeed.lua:117`, `:356`, `:486`, `:511`. **Rule:** debug-logging-§8. **Blocks the release:** no.
- **Before:** "[Gain] ITEM IN x1" is written, then nothing when every toast type turns the gain away (type off, quality too low, source hidden). Toasts held in combat and a refused toast test leave no line either.
- **After:** "[Feed] no toast for ITEM 171276: loot quality, gear source hidden", written only when no type took the gain, plus "[Feed] held: combat", "[Feed] released" and "[Feed] test refused: combat".
- **How often:** At most one line per gain, and none while toasts are off. +0 to +3 in the measured session.
- **Test:** Play a gain through each refusal, a hold with 40 gains, and a refused test: one line each. A shown toast adds none.
- **Recommendation:** Yes. It answers "my toast did not show" without a second log.

### DC-12: Stop repeating the same Holdings line on every repaint?

- **Id:** `DEBUG:noise:modules/HoldingsTab.lua:Refresh`
- **Where:** `modules/HoldingsTab.lua:724`, `modules/Progress.lua:160`. **Rule:** debug-logging-§9. **Blocks the release:** no.
- **Before:** "[UI] holdings: 2 line(s), sort=name" is written on every repaint and every step of a window resize: 100 repaints make 100 lines. A skill read the client does not answer writes "skill reason=unreadable" at every loading screen.
- **After:** Each is written when it differs from the last one, as the History and Insights summaries are.
- **How often:** The steady state falls from 300 lines to 0. The first opening writes one line, not two.
- **Test:** 100 unchanged repaints, 100 resizes and 100 loading screens add no line. A changed count or sort still does.
- **Recommendation:** Yes. A resize alone can push the useful lines out of view.

### DC-13: Accept the list of things left out of the log on purpose, dated 2026-12-31?

- **Id:** `DEBUG:missing:docs/debug.md:deliberately-not-logged`
- **Where:** `docs/debug.md:113`. **Rule:** debug-logging-§8. **Blocks the release:** no.
- **Before:** The list has reasons but no ruling date, and its heading is not the one the standard names. Three quiet cases are not on it.
- **After:** The heading becomes "Not traced on purpose" and each row gets the date. Added: a reputation gain that grows the last row, minimap and tooltip gold updates, and an item icon still loading. The note that a "Row" tag exists is corrected.
- **How often:** Documents only. +0 lines.
- **Test:** The document test: the heading is there and each row has a reason and a date.
- **Recommendation:** Yes. These lines would flood the log and answer little.

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. It was found in Bank Ledger on 2026-12-30, and the owner ruled on 2026-12-31 that it be
  reported. The vendored v1.151.1 still does it, at both timers of this addon (`modules/Browser.lua:403`, `:1238`). Not asked again.

## Side findings

- Audit row LH-107: the held key-binding repair is not dropped at stand-down. DC-6 adds its log line only.
- Audit row LH-106: a running probe survives a stand-down. Already asked there; nothing is added here.
