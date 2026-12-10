# Execution plan: LibKa0s v1.130.1 -> v1.131.0

No adopted class B or C candidate (`03_DECISIONS.md`), so Step 7 has nothing to implement. The only commit is
the re-vendor (Step 4, `PF-RV-LH: re-vendor LibKa0s v1.131.0`), carrying:

- both payloads, copied whole from the tag (`libs/LibKa0s/OptionsSkinPicker.lua`,
  `OptionsSkinPickerQueue.lua`, `Perf.lua`, `TooltipBlock.lua` change; `tests/_kit/` unchanged in content),
  after the declaration-driven prune;
- `CLAUDE.md:60` rolled v1.130.1 -> v1.131.0, `CLAUDE.md:61` `LibKa0s icons: all (icon browser).` kept;
- the 3g blocker fixes in `tests/test_libka0s_releases.lua` (exact pins to floors, a new v1.131.0 case);
- the class A proof for the skin picker close default in `tests/test_skin_picker.lua` (a new profile, a
  previewed pick, the close control: the client's default is worn and stored; asserts `forever` under
  `KA0S_KIT_CLIENT=forever`, `ka0s` on Retail);
- the count the two new cases move: `docs/test-cases.md` regenerated (3357 -> 3359) and the README test badge;
- this bundle.

Gate before the commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, every touched source under the 1500-line cap,
eol refreshed from git after the commit.
