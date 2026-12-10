# Execution plan: LibKa0s v1.130.0 -> v1.130.1

No adopted candidate (`03_DECISIONS.md`), so Step 7 has nothing to implement. The only commit is the
re-vendor (Step 4), carrying:

- both payloads, copied whole from the tag (`libs/LibKa0s/` unchanged in content; `tests/_kit/README.md`,
  `framework.lua`, `run-automated-tests.sh` at revision 74), after the declaration-driven prune;
- `CLAUDE.md:60` rolled v1.130.0 -> v1.130.1, `CLAUDE.md:61` `LibKa0s icons: all (icon browser).` kept;
- the 3g blocker fix in `tests/test_libka0s_releases.lua`: the v1.130.0 case's `KIT_VERSION` 73 pin becomes a
  floor, and a v1.130.1 case pins kit 74 and re-reads the Options and Sim minors;
- the count the new case moves: `docs/test-cases.md` regenerated (3346 -> 3347) and the README test badge;
- this bundle.

Gate before the commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, every touched source under the 1500-line cap,
eol per `git check-attr` (CRLF in the working tree).
