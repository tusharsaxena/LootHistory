Delta: LibKa0s v1.124.0 -> v1.124.1

Item RV1241-LH of the hotfix run in Ka0sAddonsCommonTasks
`docs/2026-12-02-LIBKA0S_V1_124_1_HOTFIX/00_PLAN.md`. The command ran non-interactively: Steps 0 to 4
and 8 of `/dev-copilot:wow-revendor-libka0s` (dev-copilot 2.13.0). The plan rules that nothing in
v1.124.1 is new to adopt.

## Step 0: pre-flight (this addon)

The newest single-tag bundle is `docs/revendor/2026-12-01-v1.124.0/`. It has no `01_DELTA.md`,
because the v1.124.0 copy landed in feedback round 2 (`1b6eae4`, R4.2), and the v1.124.0 run only
verified it and recorded the adoption pass (its `05_SUMMARY.md`). So there is no line 1 to check.
The history shows that `1b6eae4` rolled the line from v1.123.0 to v1.124.0. Nothing needs
correcting.

```
git log --format=%H -- libs/LibKa0s tests/_kit CLAUDE.md   # first commit naming v1.124.0 whose parent does not
-> 1b6eae4 (R4.2: Re-vendor LibKa0s v1.124.0 from the tag), parent names v1.123.0
```

## 3a. Claimed version, and the base

```
grep -n '[Bb]undles' CLAUDE.md
60:Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.124.0 (MIT).

c=$(git log -1 --format=%H -- libs/LibKa0s tests/_kit)   # 1b6eae4
git show "$c:CLAUDE.md" | grep -oE 'Bundles \[LibKa0s\]\([^)]*\) v[0-9.]+'
Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.124.0
```

The line and the last payload commit agree, so the base is **v1.124.0**. The target is the newest
tag, **v1.124.1**. `git -C ../LibKa0s ls-remote --tags origin v1.124.1` shows it is pushed
(`4b3d69b`), and the payload was taken from `git -C ../LibKa0s archive v1.124.1 LibKa0s testkit tools`.

```
git -C ../LibKa0s log --oneline v1.124.0..v1.124.1
2189d2e0 Merge fix/2026-12-02-dragplace-secret-compare: v1.124.1, secret-safe number readers
b295f4e9 v1.124.1: Address review findings
e9592d61 v1.124.1: Every payload number reader asks issecretvalue first
19b18d98 WidgetsDragPlace 2: Ask issecretvalue before comparing a placed number
80dcfc93 Merge feat/2026-12-01-revendor-libka0s-v1-124: sync docs for the v1.124.0 re-vendor (SD124-LK)
a6e79c76 SD124-LK: Sync docs for the v1.124.0 re-vendor
```

## 3b. Actual version

`diff -rq` of the payload against `git archive v1.124.0` shows only
`Only in <v1.124.0>/LibKa0s/media/sounds: callout`, which is the declared sound prune (this addon has
no `LibKa0s sounds:` line, so it ships none). The bytes match the claim.

## 3c. Per-file minor delta (107 files in the tag's `LibKa0s.xml`; only the movers listed)

| File | v1.124.0 | v1.124.1 |
|---|---|---|
| `Feed.lua` | `MINOR` 3 | 4 |
| `FeedModel.lua` | `MODEL_MINOR` 5 | 6 |
| `FeedRow.lua` | `ROW_MINOR` 4 | 5 |
| `FeedRowFit.lua` | `FIT_MINOR` 1 | 2 |
| `FeedInput.lua` | `INPUT_MINOR` 2 | 3 |
| `FeedPreview.lua` | `PREVIEW_MINOR` 1 | 2 |
| `Callout.lua` | `MINOR` 6 | 7 |
| `WidgetsDragPlace.lua` | `PLACE_MINOR` 1 | 2 |

The version keys are now Widgets 31.4.7.18.3.8.8.7.3.2.2, Feed 4.6.5.2.3.2 and Callout 7.1.1.6. No file
was added or removed, no `NEEDS_*` floor rose, and no consumer file is behind, so there is no
cross-major skew.

## 3d. Diffs before the copy

```
diff -rq --strip-trailing-cr <v1.124.1>/LibKa0s libs/LibKa0s
  the eight files above differ
  Only in <v1.124.1>/LibKa0s/media/sounds: callout     (the declared sound prune)
diff -rq --strip-trailing-cr <v1.124.1>/testkit tests/_kit
  (empty)
```

## 3e. Consumption map

```
grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v '/libs/' | grep -v '/tests/'
```

The addon looks up 27 majors, among them `LibKa0s-Feed-1.0` (10 sites), `LibKa0s-Callout-1.0` (3) and
`LibKa0s-Widgets-1.0` (37). It never calls the place spec (`handle:Place()`). Its only `:Place()` is
the Feed's own strip dock, inside the library (`libs/LibKa0s/FeedInput.lua:106`).

## 3f. Kit revision

```
grep -n 'Kit.VERSION *=' <v1.124.1>/testkit/framework.lua tests/_kit/framework.lua
<v1.124.1>/testkit/framework.lua:20:Kit.VERSION = 68
tests/_kit/framework.lua:20:Kit.VERSION = 68
```

The kit stays at revision 68. Both payloads are still copied whole, which keeps the pairing rule
(kit revision 11 or later with LibKa0s v1.9.0 or later).

## 3g. Contract delta

Majors that moved and that this addon consumes: Widgets, Feed and Callout. I diffed the API
documents (`git show v1.124.0:docs/api/<M>/version-<old>-docs.md` against
`v1.124.1:docs/api/<M>/version-<new>-docs.md`):

- Widgets `version-31.4.7.18.3.8.8.7.3.2.2-docs.md`, "What changed at this version": "No member,
  field or default changes." The consumer owes "nothing in code".
- Feed `version-4.6.5.2.3.2-docs.md`, "What changed at this version": "No member, field or default
  changes." The consumer owes "nothing".
- Callout `version-7.1.1.6-docs.md`, "What changed at this version": "No member, field or default
  changes." The consumer owes "nothing".

Only private `finite` readers changed: each now asks `issecretvalue` before it compares. This addon
has no `__Attach*` site (`grep -rn '__Attach' --include='*.lua' --exclude-dir=libs --exclude-dir=_kit`
finds nothing).

**Blockers:** none.

## 3h. Tags vendored but never recorded

```
vendored (since the store's first bundle, 2026-08-25) minus recorded:
v1.122.0
v1.123.0
```

Both arrived in feature-run re-vendors: v1.122.0 in `ba2dff5`, and v1.123.0 in `14b4849` (round 2,
before the tag's final cut). Neither got a bundle. This run writes the span bundle
`docs/revendor/2026-12-02-v1.122.0-v1.123.0/` beside this one.

## 3i. The icon declaration

```
grep -n 'LibKa0s icons:\|LibKa0s sounds:' CLAUDE.md
61:LibKa0s icons: all (icon browser).
```

The icons line is kept. It sits on the next line after the provenance line, which is a sentence of
its own, so no split is needed. With `all`, the prune does nothing to icons. There is no sounds line,
so the prune keeps no sound pack.

## 3j. Tests that assume the whole icon folder

`tests/test_libka0s.lua:697` and `tests/test_mediasetup.lua:122,147` read `media/icons/`. With `all`,
the whole folder ships, so none of them blocks.
