# Test Cases

The full inventory of every headless test case in this repo, grouped by the suite file it
lives in. The `## Totals` table below counts the cases that run: its **Total** is the
authoritative pass count, and the README test badge and any count quoted in the docs must equal
it. A declared skip is listed by name in its group and counted on the `Skipped` row, never in
Total.

**Generated — do not hand-edit.** Regenerate with `lua tests/run.lua --list > docs/test-cases.md`.

### test_loadorder.lua (16)

- loadorder: tocFiles returns every addon lua file, in TOC order
- loadorder: core/MediaSetup.lua loads before core/Constants.lua
- loadorder: the settings seams load before every file-load reader, annotated
- loadorder: tocFiles skips libs, directives and comments
- loadorder: tocFiles converts backslashes to forward slashes
- loadorder: every derived path exists on disk
- loadorder: the runner loaded exactly the TOC's files, in the TOC's order
- loadorder: tests/perf.lua derives its list from the TOC too
- loadorder: xmlFiles returns every LibKa0s script the vendored XML lists, in its order
- loadorder: the runner loaded exactly the vendored XML's library files, in its order
- loadorder: the runner loads LibRangeCheck-3.0 (after CallbackHandler-1.0) as the TOC does, and it registers whole
- loadorder: the loaded library registered — NS.Perf is the lib, not the degradation stub
- loadorder: tests/perf.lua derives its library half from the vendored XML too
- loadorder: LibStub raises for a missing major without the silent flag
- loadorder: LibStub returns nil for a missing major with the silent flag
- loadorder: LibStub keeps the higher minor when a major registers twice

### test_schema.lua (36)

- FormatSchemaValue formats by type
- ValidateSchema resolves every real path against defaults (0 errors, 0 missing)
- ValidateSchema reports a planted path that does not resolve against defaults
- ValidateSchema flags an invalid page/type as a shape error
- ValidateSchema prints through NS.Print, resolved at call time, with no hand-typed tag
- every schema row carries a label and a tooltip description
- every schema path is unique
- every schema row declares a default
- every row's default matches the value in defaults.profile
- every persisted profile default is reachable from a schema row
- every number row declares a usable min/max range
- every string row supplies a values source
- every row on every page carries a `group`
- no color row carries `disabledIf`, and every pair declares whose class it means
- `disabledIf` names a real sibling setting
- every schema row lands on a page the panel actually builds
- the schema runtime is LibKa0s-Schema-1.0's, over the live schema array
- the minimap row survives a sweep, and a named reset still resets it
- SetByPath refuses a path with no schema row, and stores nothing
- ResolvePath walks a dotted path
- ResolvePath returns nil for a missing branch instead of raising
- ResolvePath still handles a flat key
- SetPath writes through a dotted path and creates intermediate tables
- ValidateSchema resolves nested paths against defaults.profile
- each unit's row set for a page is the same size
- FormatSchemaValue resolves the Slash major at load, never per call
- a build without LibKa0s-Slash-1.0 falls back to a minimal FormatSchemaValue
- degraded Schema stub: SetMany refuses the whole batch on one invalid entry
- degraded Schema stub: SetMany refuses an unknown path with its index
- degraded Schema stub: a valid SetMany stores both, reacts once each, announces per write
- degraded Schema stub: SetMany announces once through announceBatch when given
- degraded Schema stub: a writeThrough path with no row stores raw and announces a synthetic row
- degraded Schema stub: a row-less path outside writeThrough is still refused
- degraded Schema stub: row.normalize's answer is stored, and a nil answer refuses
- degraded Schema stub: Get forwards the instance id to a row's own get
- degraded Schema stub: ApplyDefault forwards the instance id to Set

### test_database.lua (32)

- database: the account-wide schemaVersion default is 0 (savedvariables-§1)
- database: the ladder holds six steps, v0 -> v1 (the frame defaults), v1 -> v2 (band rules), v2 -> v3 (own looks), v3 -> v4 (band set origins), v4 -> v5 (per-character band sets) and v5 -> v6 (the band set assigned to each character), and a fresh install is stamped 6
- database: RunMigrations is a safe no-op when the DB is absent
- database: the runner climbs every step, stamps each, and is idempotent
- database: a step that raises leaves the stamp unmoved and says so once in chat
- database: InitDB produced a profile carrying every default key
- database: Backfill fills only missing keys, deep-copied, and keeps a stored false
- database: the session-only state is in no defaults tree
- database: a profile reset re-reads the latch and traces once
- database: test_template_fill_missing_keys — a stored container gains what a later build added
- database: the load pass repairs a container whose band set ids name no stored set
- database: test_first_run_seeds_presets — a fresh profile gets the creating class's own set alone
- database: a Devourer's seed is its spec's set alone
- database: the load pass normalizes a stored band set and repairs its counter and order
- database: the active profile was prepared at load
- database: step 1 writes border opacity 100% and the plain dot onto every stored container, in every profile
- database: step 1 runs once, and a container made after it takes the new defaults
- database: step 1 through the real InitDB, against a stored v0 RangeMasterDB with two profiles
- database: a new container's frame defaults are a 25% border and a background
- database: step 2 turns each v1 preset shape into rule bands and keeps its yards
- database: step 2 converts a custom set, and reads a friendly-only set as friendly, in every profile
- database: step 2 is idempotent and keeps a rule a band already carries
- database: step 2 runs on a profile with no usable order and a container with no set (review D6)
- database: step 2 on a fresh profile changes nothing, and the load pass then seeds rule presets
- database: test_backfill_plate_part_and_level — a container stored before Attach to part and Frame level reads the plate and Auto
- database: a new container keeps its own looks, in the template and on the rows
- database: the Ka0s preset is frameless under a skin with a border of its own
- database: step 3 takes back what the retired skin step wrote, in every profile it reached
- database: the load moves nothing onto the skin
- database: step 4 back-fills origin by a unique, case-blind preset name match, in every profile
- database: step 4 leaves a name two presets share alone
- database: step 4 through the runner from v3, then a fresh profile's seed carries its origins

### test_bandsets.lua (40)

- bandsets: test_resolve_by_max — (20, 25) in Melee / Ranged lands in MID 20-30
- bandsets: test_resolve_by_min — matchBy min reads the near bound
- bandsets: test_resolve_open_ended — (40, nil) is out of range under either matchBy
- bandsets: test_resolve_unknown — unknown state reads the unknown band
- bandsets: test_resolve_none_nil — no unit resolves to nil
- bandsets: test_bandset_normalize — overlaps, gaps and order are repaired
- bandsets: normalize swaps a reversed band, closes a gap and drops a swallowed one
- bandsets: normalize gives an open-ended band in the middle the next band's edge
- bandsets: normalize turns an empty set into one band over everything
- bandsets: normalize fills a band's colors and repairs matchBy and the unknown band
- bandsets: Create, Rename, Duplicate and List keep the order and announce each change
- bandsets: names stay unique: Create, Duplicate and Rename suffix a taken name, in any case
- bandsets: test_bandset_delete_reassigns — containers on a deleted set move to the default
- bandsets: Delete honors reassignTo, refuses the last set and an unknown id
- bandsets: Delete moves the containers through the container registry's writer (NS.CM.SetField)
- bandsets: deleting the default set makes the next one the default
- bandsets: test_for_unit_friendly_override — a friendly unit reads bandSetFriendly when set
- bandsets: test_hunter_preset_per_client — Forever has the 5-8 dead zone, Retail does not
- bandsets: the four presets have the spec's shape, every one well formed
- bandsets: every class has its own preset per client, at its DB2 range tiers (RangeMaster#20)
- bandsets: every rule of a class preset names a role its class has anchors for on that client
- bandsets: the running client's class presets are the ones Create and the seed take
- bandsets: DefaultFor picks the class's own preset, and an unknown class gets Melee / Ranged
- bandsets: SetBandSound writes one band's sound, announces, and refuses a bad set or band
- bandsets: a restore never rewinds the id counter, so a later Create mints an id never used
- bandsets: SetBandRule writes a band's rule as a copy, nil makes a yard band, and announces
- bandsets: SetBandRule refuses a bad set, band, type, role or spell list, and announces nothing
- bandsets: a set made from a preset remembers it as origin; Duplicate copies it, a bands array has none
- bandsets: the first-run seed stores each seeded set's preset as its origin
- bandsets: PresetKeys lists every class preset, then the generic ones, each once
- bandsets: Diff answers an empty list for an untouched preset copy and an entry per edited field
- bandsets: Diff reads a band count change as one entry, ignores sounds and a missing alpha
- bandsets: Diff is nil with no origin or no such preset on this client, and IsModified is false
- bandsets: RestorePreset puts the origin's bands, matchBy and unknown back, keeping name, id and origin
- bandsets: RestorePreset with keepSounds keeps each band's sound by index
- bandsets: RestorePreset refuses an unknown set and one with no origin, and announces nothing
- bandsets: CopyFrom a preset replaces the bands, sets the origin, and takes general fields only when asked
- bandsets: CopyFrom one of my sets takes its bands, its sounds when asked, and its origin
- bandsets: CopyFrom refuses copying into itself, an unknown target, source or preset, and announces nothing
- bandsets: a Snapshot taken before RestorePreset or CopyFrom undoes it whole, origin included

### test_bandset_choice.lua (29)

- bandset choice: two characters sharing one profile keep separate selections
- bandset choice: a new character with no pick gets its own class preset
- bandset choice: a deleted set falls back, on every character, and a named target moves the pick
- bandset choice: friendly nil follows hostile; false is Same as Band set; an id is the override
- bandset choice: the v5 step keeps the migrating character's pick, but never another class's set
- bandset choice: profile copy carries the picks, reset forgets them, a container copy copies them
- bandset choice: with no character store the profile fields are read and written as before (spec C8)
- bandset choice: the AceDB profile events reach every character's picks
- bandset choice: the load pass drops a pick on a deleted container
- bandset choice: a shipped set follows the spec, and an edited or chosen one stays (RangeMaster#25)
- bandset choice: Copy settings without the band-set sections leaves the picks alone
- bandset choice: other characters' picks are counted for the Used by line
- bandset assignment: written at a character's first load on a profile, and shown as its default
- bandset assignment: a swap away and back, another profile and a /reload change nothing
- bandset assignment: an edited or renamed copy of the class set is reused, never duplicated
- bandset assignment: 'Use for this character' changes it; every container without a pick follows
- bandset assignment: 'Use for this character' moves the containers the v5 step pinned to the old default
- bandset assignment: deleting an assigned set moves the assignment, and never re-creates the preset
- bandset assignment: deleting its own set never moves a character onto another class's
- bandset assignment: a profile copy copies every character's, a reset or delete forgets them
- bandset assignment: the Ka0s container preset reads it, never a set matched by name
- bandset assignment: a Devourer whose spec is not readable yet is assigned at the first event that reads it
- bandset assignment: the schema is v6, and no character store means no assignment (spec C8)
- bandset seeding: a new profile holds its creator's set alone, and grows as characters arrive
- bandset seeding: a Devourer's new profile, seeded before the spec reads, holds its own set alone
- bandset seeding: a Devourer leaves a Demon Hunter set alone once it is edited or someone uses it
- bandset choice: the Caster 40 a Devourer was given before #25 becomes Devourer; a deleted preset stays gone
- bandset seeding: a container preset adds no set; only the class's set is ever made for you
- bandset seeding: an existing profile keeps every set it has (owner: new profiles only)

### test_container_manager.lua (20)

- cm: test_create_defaults_unit_target — a bare Create is a target container on the default set
- cm: Create stores no spell list (the chips resolve to the class seeds) and takes a unit and opts
- cm: test_unique_name_suffix — a taken name gets the next free number
- cm: Rename trims, keeps names unique and refuses a blank name or an unknown id
- cm: SetField stores elements.order only as an arrangement of the four elements, each once
- cm: test_delete_removes_from_order — the member and its order slot both go
- cm: test_duplicate_deep_copy — a duplicate is its own tables, after its source
- cm: CopySettings copies the named sections deep, and never identity or placement
- cm: Snapshot and RestoreSnapshot put the registry back exactly, ids included
- cm: test_apply_coalesced_once_per_frame — many writes in one frame announce once
- cm: test_apply_deferred_in_combat — a flush in combat waits for PLAYER_REGEN_ENABLED
- cm: a stood-down addon arms no apply timer, and the stand-up announces once
- cm: a restore never rewinds the id counter, so a later Create mints an id never used
- cm: Create keeps its positional unit; opts.unit cannot smuggle in an unwatched one
- cm: a profile switch announces CONTAINERS_CHANGED once, on the next frame
- cm: MarkSeeded is the first-run sentinel's one runtime writer
- cm: spell chips follow the character until a list is stored (a shared profile, two classes)
- cm: test_spell_chip_list_by_class — SetField stores a class's list, keeps the others, and an empty one returns to the seeds
- cm: test_spell_chip_list_forever — a Forever character reads the Forever seeds and its own list
- cm: test_spell_chip_list_legacy — the load pass gives a bare stored list to the loading class

### test_presets.lua (17)

- presets: test_six_presets — the picker's six, in order, each with its own elements on the same four homes
- presets: test_simple_to_advanced_plain — the four lighter presets hold four containers, no sound, no friendly set
- presets: test_expert_shape — six containers: the four with spell chips, both plates and the sound
- presets: test_preset_healer_only_yours — Expert and Ka0s make no Healer set, and use the one you made for friends
- presets: Expert keeps a sound the player already put on the out-of-range band
- presets: test_preset_undo_restores — Undo puts back the containers and band sets from before
- presets: an unknown key applies nothing and keeps the Undo slot
- presets: Describe answers each preset's name, container count and bullet items
- presets: test_preview_swap_restores — a later pick in the picker drops what Expert's preview added to the band sets
- presets: an apply announces CONTAINERS_CHANGED once, on the next frame
- presets: a profile switch, copy or reset drops the Undo slot, so no other profile is overwritten
- presets: Expert puts the OOR sound on through the band-set writer, which announces it
- presets: test_preset_homes — each unit has one home on screen, the same in every preset, none shared
- presets: test_any_reaction — every preset container shows for any unit, friend or foe
- presets: test_plate_containers_cast_bar_flush — every preset container on a nameplate: cast bar while casting, offsets 0
- presets: test_ka0s_shape — the owner's Ka0s profile: five containers, number + text, any unit
- presets: test_ka0s_class_set — Ka0s finds the class's own set by name, whichever set is the default

### test_seed.lua (12)

- seed: a new profile loads with the Simple preset's four containers, once
- seed: the seeded containers are the ones an Apply of Simple writes
- seed: the real InitDB seeded the harness's brand-new boot profile
- seed: a seeded profile the player emptied is never reseeded
- seed: an upgrade seeds only a profile still owed its picker with nothing in it
- seed: Not now, the close mark and Escape on the first-run picker all keep the seed
- seed: Apply over the untouched seed replaces it with no confirm, and Undo puts the seed back
- seed: Apply over a seed the player edited asks first
- seed: Apply over a seed with a container deleted asks first
- seed: only the first-run showing skips the confirm; /rm preset over the seed asks
- seed: the seeded containers use the character's band set exactly as an Apply of Simple does
- seed: a new profile and a reset are seeded; a copy is not

### test_number_format.lua (6)

- number: the six formats on the bracket (20, 25)
- number: an open-ended bracket reads 40+ in every format, never an invented far bound
- number: an unknown range reads the band set's unknown label in every format
- number: no unit reads nothing, and an unknown format reads as range
- number: a known state with no far bound and no near bound reads unknown, not 0
- number: every format writes the bracket trimmed to the drawn band's span (the owner, 2026-11-24)

### test_container_render.lua (46)

- render: an enabled container gets one pooled instance, watching its unit, drawn at once
- render: Release returns the frame to the pool cleanly, and the next Acquire reuses it
- render: a deleted or disabled container's instance goes back to the pool on the next apply
- render: a nameplates container gets no single instance (the plate anchors own those)
- render: the stand-down parks every instance, and the stand-up draws them again
- render: test_text_set_only_on_change — two identical renders set the text once
- render: test_recolor_only_on_band_change — a new bracket in the same band paints no color
- render: test_color_modes — band, fixed and class, for the number, the border and the fill
- render: test_fixed_follows_skin — Fixed with Use the skin's color draws the skin's color, Band and Class ahead of it
- render: test_font_follows_skin — Font flags From skin read the skin's outline; Use the skin's shadow reads its shadow
- render: test_border_follows_skin — Use the skin's border draws a skin's real bar border, a skin's None the stored one
- render: the border paints at its own opacity, 25% by default, in every color mode
- render: an unknown range reads the set's gray ? on every element, never a band
- render: an open-ended bracket reads 40+ and the out-of-range band
- render: no unit hides a container that hides with no unit, and shows one that does not
- render: test_hidden_elements_not_created — only the enabled elements are built
- render: an element turned off after it was built is hidden and laid out of the row
- render: test_element_order_row_and_column — elements.order, in a row and in a column
- render: test_fixed_size — a fixed-size container keeps its width and height, the elements centered
- render: the layout's scale and alpha reach the root frame
- render: the indicator shapes draw this addon's textures, recolored by band
- render: the indicator draws its stored shape in its stored style, unknowns falling back
- render: every shape and style the panel offers is one the element draws, none falling back
- render: the default indicator style is matte
- render: the bar indicator is LibKa0s-Widgets' data bar, fuller the nearer the band
- render: spell chips are colored by each spell's own answer, and only when it changes
- render: a steady read re-resolves a rule band when its anchor's answer moves
- render: test_friendly_uses_friendly_set — a friendly unit reads the friendly override
- render: a band set edit repaints every instance on it
- render: RANGE_UPDATED reaches every instance on that unit, and only those
- render: the bar indicator repaints its fill in each new band's indicator color
- render: a target swap at the same bracket re-resolves the band set through the event path
- render: a reaction change on the same unit (UNIT_FACTION) re-resolves the band set
- render: a target swap at the same bracket asks every spell chip again
- render: a spell chip's answer moving inside one bracket is drawn on the next tick
- render: colorMode class reads the TRACKED unit's class, and follows a target swap
- render: colorMode class in test mode with no unit draws the player's class, a real unit still wins
- render: a skin change in combat re-applies nothing until combat ends
- render: an element font naming a LibSharedMedia key draws that face at the stored size
- render: an element's shadow turns the font string's shadow offset on and off
- render: a LibSharedMedia border draws on a backdrop of its own, band-colored, its tiling tracked
- render: a stored container draws at login, whatever the skin settings are
- render: a container with no stored chip list draws the logged-in character's class chips
- render: test_chip_spacing — the chips stand `spells.spacing` px apart, 2 by default, and the row's width follows
- render: test_unknown_chip_spell — a listed spell this client cannot name draws the question mark and reads as unknown
- render: test_hud_icons_cropped — the spell chips and the indicator's icon shape crop 0.08 a side, the shapes draw whole

### test_container_art.lua (2)

- render: every indicator shape x style ships as a white 128x128 uncompressed 32-bit TGA
- render: the halo-free styles draw each shape at the old art's fill, glowing and neon smaller

### test_container_caption.lua (20)

- render: test_caption_text — the caption reads the container's name until it has its own, and follows a rename
- render: test_caption_hidden — off by default and while disabled, the root sized as before
- render: test_caption_no_text — an enabled caption with no text and no name draws nothing
- render: test_caption_wider_taller — a caption larger than the elements centers them on it
- render: test_caption_alone — with every element off the caption is drawn with no gap
- render: test_caption_remeasured — a caption measured short at the apply is corrected on a band change
- render: test_caption_positions — top, bottom, left and right, inside the padding, the root grown to hold it
- render: test_caption_outside — outside on each side: on the root's edge by the gap, the root the elements' size
- render: test_caption_inside_sides — the stored plain sides read as inside, an unknown one as inside top
- render: test_caption_outside_lift — an outside-top caption lifts the drag strip and the preview strips over it
- render: test_caption_lift_without_place_spec — without the library's place spec, the HUD-docked TestStrip takes a caption's new gap
- render: test_caption_fixed_size — a fixed-size container keeps its box, the caption inside it
- render: test_caption_color_modes — band, fixed and class, as the elements
- render: test_join_default — number and text are one line by default, the label in its own color
- render: test_join_order_and_off — text first follows the order; off draws two cells again
- render: test_join_needs_both — with the text hidden the number reads as before
- render: test_align — left, center and right place the line in its cell and the block in a fixed box
- render: test_band_span — the Band span format writes the band's reach, not the bracket
- render: test_band_span_spell — a spell band's span is its anchor's reported reach (Hawk Eye 8-41)
- render: test_align_with_caption — the elements follow the container's Align, not the caption's

### test_container_layout.lua (1)

- layout: every caption position x sizing x direction x alignment lays out as the snapshot

### test_anchors_screen.lua (26)

- anchors: a screen container sits at its stored point on UIParent
- anchors: a stored point the client does not know falls back to CENTER
- anchors: a locked screen container shows no drag strip; unlocking shows it, locking hides it
- anchors: test_strip_clears_outside_caption — the drag strip sits over an outside-top caption
- anchors: test_screen_drag_saves_point — a drag on the strip saves point and offsets through NS.CM
- anchors: test_screen_drag_clamps_to_rows — a drag past the X and Y rows' range stores the range's edge
- anchors: a drag is refused in combat, and nothing is saved
- anchors: test_unlock_parks_cursor — unlocked, a cursor container waits at its screen point with a strip
- anchors: test_unlock_strip_on_every_container — a frame container wears a muted strip it cannot drag by
- anchors: test_tagged_handle_is_the_marker — while the tagged drag strip shows, the TestStrip hides
- anchors: test_strip_label_escapes — the strip's tints are the skin's token escapes, else the host colors
- anchors: test_strip_marks — the strip's settings mark opens the display, its close mark disables it
- anchors: test_strip_three_marks — the built strip carries ? settings close, each mark wired and explained
- anchors: Reset position puts every screen container back at its default point
- anchors: switching a container's mode detaches the old anchor
- anchors: a container leaving the screen anchor is no longer clamped to the screen
- anchors: a right-click anywhere on the screen strip opens what its gear opens
- anchors: test_strip_refits_to_its_label — the strip is sized to its label on the unlock and on a tag
- anchors: test_locked_preview_strip_on_display_edge — locked, the TestStrip sits on the display's top edge, over an outside-top caption
- anchors: test_strip_place_spec — the strip hands its placement to the library: an extent, no grow, no drop
- anchors: test_strip_width_floors_on_extent — the strip is as wide as the display, or its own label and marks
- anchors: test_locked_preview_strip_width — locked, the TestStrip is as wide as the display or the bare marks, whatever the last unlock left
- anchors: test_refresh_lift_spares_hidden_and_combat — a re-layout re-places the strip only while something shows, out of combat
- anchors: test_strip_flips_at_screen_top — near the top the drag strip and the TestStrip go under the display together
- anchors: test_every_move_places_strip — a drag's stop, an apply, a lock change and a re-layout each place the strip
- anchors: test_extent_clears_below — a flipped strip clears an outside-bottom caption and a stand-in below

### test_anchors_frame.lua (25)

- frames: the providers name Blizzard's and EllesmereUI's frames per unit, and nothing for mouseover
- frames: the ElvUI and Shadowed Unit Frames providers name each addon's frames per unit (RM#10)
- frames: Resolve finds ElvUI's and Shadowed Unit Frames' live frames, and nil while one is missing
- frames: Unit frames from offers every provider, in order, each naming the target's frame but custom (RM#10)
- frames: Resolve answers the live global frame, and nil for a missing, forbidden or non-frame one
- frames: test_frame_blizzard_target — a target container anchors to TargetFrame
- frames: an EllesmereUI container anchors to EllesmereUI's frame for its unit
- frames: an ElvUI or Shadowed Unit Frames container anchors to that addon's frame for its unit
- frames: a Shadowed Unit Frames frame built after login is found on ADDON_LOADED
- frames: test_preview_on_elvui_and_suf — Test mode draws an ElvUI container on ElvUF_Target and a Shadowed Unit Frames container whose frame is missing at its screen point, each with the amber strip, and the frame arriving moves it on
- frames: a new frame container sits on its frame at the frame default point, whatever its id
- frames: a screen position does not carry onto the unit frame when the mode changes
- frames: test_frame_missing_then_loaded — hidden with one debug line, anchored on ADDON_LOADED
- frames: a frame that appears by PLAYER_ENTERING_WORLD is found there too
- frames: test_frame_anchor_deferred_in_combat — no anchor write in combat, done on the leave edge
- frames: test_mouseover_frame_falls_back_to_cursor — a mouseover container on a unit frame follows the cursor
- frames: a mouseover container on a named custom frame stays on that frame
- frames: a frame that will not take the anchor hides the container instead of raising
- picker: NamedAncestor walks to the nearest named ancestor, skipping UIParent and forbidden frames
- picker: Enter on a named frame calls back with its name and ends the pick
- picker: a mouse press neither picks nor cancels (the click belongs to the game)
- picker: a stand-down drops the pick's callbacks
- picker: refused in combat with one gray line, and combat during a pick cancels it
- picker: Escape cancels
- frame picker: test_picker_label_skin — the label draws in the skin's accent and the skin's body face

### test_anchors_nameplate.lua (32)

- plates: test_nameplate_own_plate_follows_target_change — the target container moves to the new target's plate
- plates: test_expert_plates_out_of_combat — Expert's plate containers show out of combat
- plates: a target with no plate hides the container, and its plate coming into view shows it
- plates: a removed plate is told apart by its frame — another plate going leaves the target where it is
- plates: a pet container on its own nameplate is hidden (a pet has no plate in practice)
- plates: test_nameplates_instance_per_hostile_plate — one instance per hostile plate, each on it
- plates: plates already shown when a nameplates container is created get instances on its apply
- plates: test_nameplates_friendly_toggle — includeFriendly gives friendly plates an instance too
- plates: a reaction change (UNIT_FACTION) moves a plate in or out
- plates: test_nameplate_recycle — REMOVED releases the plate's instance, and the stale token errs nowhere
- plates: a plate not populated at ADDED is picked up by the next frame's re-check
- plates: test_forbidden_plate_skipped — a forbidden plate gets no instance and no anchor
- plates: deleting the nameplates container releases every plate instance
- plates: the stand-down releases every plate instance and leaves no re-check armed; the stand-up rescans
- plates: test_except_target_skips_the_target_plate — no instance on the target's plate, one on every other
- plates: test_except_target_follows_retarget — a retarget moves the gap to the new target's plate
- plates: test_except_target_plate_arriving — the target's plate coming into view gets no instance
- plates: test_all_nameplates_keeps_the_target_plate — plain All nameplates still draws on the target's plate
- plates: test_except_target_is_a_plates_unit — no sound, no single instance, the plate rows
- plates: test_strata_reaches_every_plate_instance — a Frame strata write re-seats the per-plate and own-plate roots, and no child keeps one
- plates: test_strata_write_relays_the_levels — the ladder is laid again after the client resets it on a strata write
- plates: test_frame_level_orders_within_the_strata — a Frame level puts the root at a fixed place, 1 under every Auto one
- plates: test_castbar_provider — EllesmereUI's cast bar first, then the client's castBar or CastBar, else nil
- plates: test_castbar_attach_own_plate — a target container set to Cast bar sits on its plate's cast bar
- plates: test_castbar_attach_every_plate — each per-plate instance sits on its own plate's cast bar, EllesmereUI's where it has one
- plates: test_castbar_falls_back_to_the_plate — no cast bar, or one refusing the anchor, leaves it on the plate
- plates: test_castbar_found_a_frame_later — EllesmereUI building its plate after ADDED moves the container onto its cast bar on the re-check
- plates: test_attach_part_three_choices — Nameplate, Cast bar, and Cast bar while casting (the plate between casts)
- plates: test_cast_event_before_the_bar — the owner's order: the event first, the bar shown or hidden after
- plates: test_cast_bar_already_shown — a plate placed mid-cast starts on its shown bar; an event re-reads it
- plates: test_cast_with_no_cast_bar — while casting, a plate with no cast bar keeps the container on the plate
- plates: test_cast_events_registered_ifvalid — every cast event is in the lifecycle list, ifValid, on one handler

### test_anchors_cursor.lua (7)

- cursor: test_cursor_single_onupdate — three cursor containers, one OnUpdate script
- cursor: the follow places each shown container at the cursor over UIParent's scale, plus its offset
- cursor: a container drawn at another scale is placed in its own units
- cursor: the follow runs only while a cursor container is shown
- cursor: a container leaving the cursor mode, or deleted, drops out of the follow
- cursor: the stand-down leaves the follow disarmed, and the stand-up arms it again
- cursor: a new cursor container sits at the cursor default offset, whatever its id or screen point

### test_anchors_mockplate.lua (6)

- mockplate: test_unlock_draws_preview_plate — an own-plate container sits beside a stand-in plate while unlocked
- mockplate: test_preview_plate_follows_settings — a nameplate point or offset written while unlocked re-places it
- mockplate: test_strip_clears_preview_plate — the drag strip is lifted over a plate above the container
- mockplate: test_nameplates_stand_in — an All nameplates container's stand-in sits beside a stand-in plate
- mockplate: test_combat_ends_preview_plate — combat puts the container back on its plate
- mockplate: test_preview_plate_keeps_stock_look — the stand-in keeps a nameplate's look under every skin

### test_visibility.lua (11)

- visibility: test_visibility_matrix — combat any/in/out x reaction any/hostile/friendly x hideNoUnit
- visibility: with no state given, the unit's existence is asked
- visibility: an unreadable reaction never passes a hostile or friendly rule
- visibility: test_ooc_alpha — oocAlpha applies out of combat only, inside the Master opacity
- visibility: the General visibility dropdown wraps every container's own rules
- visibility: the combat edge flag counts as combat before the lockdown answers it
- visibility: an in-combat container shows on the combat edge and hides on the leave edge
- visibility: a hostile-only container follows the unit's reaction
- visibility: the frame's opacity is the layout's times oocAlpha out of combat
- visibility: writing General visibility or Master opacity re-evaluates every container
- visibility: Master scale multiplies each container's own scale on the next apply

### test_sounds.lua (15)

- sounds: test_settle_200ms — a band's sound waits out the settle, then plays once
- sounds: a band left inside the settle never plays, and coming back to the settled one is quiet
- sounds: test_gap_1s — a second band settling inside the gap is silent
- sounds: test_silent_first_band — the first band after a unit change is silent
- sounds: test_no_sound_for_nameplates — a nameplates container never sounds
- sounds: test_gap_1s — the gap holds across a unit change (the gap is the container's, not the unit's)
- sounds: test_no_sound_for_nameplates — the Test mode stand-in of a nameplates container is silent
- sounds: a container with sounds off, or a band with no sound, plays nothing
- sounds: a key LibSharedMedia does not know plays nothing, and a raising client is contained
- sounds: through the render path, a band change plays after the next steady read
- sounds: a hidden container plays nothing
- sounds: test_delay_and_interval — the container's own Sound delay and Sound interval time its sounds
- sounds: the Sound delay and Sound interval rows, in range, and backfilled into a stored container
- sounds: the out-of-range key the Expert preset uses is built in
- sounds: an unlocked placeholder's steady reads touch no band sound state

### test_compat.lua (14)

- compat: the client answer follows the kit profile this run uses
- compat: ForClient serves nil and both everywhere, this client's token, and raises on a typo
- compat: every wired member is the library's on a full load
- compat: the guards follow the client's issecretvalue
- compat: the degraded load answers Retail and keeps the guards' one-rung bodies
- compat: no file outside the library reads a WOW_PROJECT global or an interface number
- compat: AnchorInRange answers the client's true and false for a known, usable spell
- compat: AnchorInRange answers nil for an unknown, unusable, non-number or unanswered spell
- compat: AnchorInRange answers nil, never false, on a secret or a raise
- compat: CurrentSpellID resolves a rank-1 ID to the learned rank by name
- compat: CurrentSpellID keeps the ID when the name lookup has nothing, and nil for an unknown spell
- compat: CurrentSpellID follows a known override and ignores an unknown or secret one
- compat: ShapeshiftFormID answers the form, nil for none, a secret, a raise or no API
- compat: the degraded load's anchor reads answer nil

### test_range.lua (60)

- range: test_known_bracket — a 20 to 25 yd answer reads known 20, 25
- range: the library is asked with no cache of its own (maxCacheAge 0)
- range: test_open_ended — a min with no max reads known and open-ended
- range: test_secret_is_unknown — a secret bound reads unknown, never out of range
- range: test_error_is_unknown — the library raising reads unknown, and nothing escapes
- range: test_no_unit_is_none — a unit that does not exist reads none, and is never queried
- range: test_memo_one_query_per_tick — three reads of one unit in a tick are one query
- range: test_range_unit_vanishes — a unit gone after BeginTick reads none, no error
- range: the memo is keyed by unit token, nameplate tokens included
- range: test_spell_unknown_spell_nil — a spell the player does not know answers nil
- range: a known spell that is unusable right now is not trusted (research lesson 9)
- range: a secret or raising usability answer is not trusted
- range: InSpellRange answers nil for a secret, an error or a missing unit
- range: test_forever_ladder — Forever's ladder holds only the reliable yards
- range: the interact rungs are race-adjusted
- range: a known seed spell is a rung at its own max range; unknown, min-range and secret are not
- range: on Forever an empty library answer falls back to the ladder
- range: the ladder walk is open-ended past its last rung
- range: the Forever walk trusts a spell rung only while the spell is usable
- range: friendly in combat, the ladder asks spells only (items and interact are blocked)
- range: Rebuild is debounced to one rebuild after the last call
- range: a Rebuild asked while stood down arms nothing and runs at the stand-up
- range: every class seed table is well-formed on both clients
- range: every class has anchors on both clients, a non-empty ranged role, roles from the three or the tiers
- range: the anchors carry the critic's corrections
- range: no ladder seed is a min-range spell (seed validation, 2026-11-25)
- range: a rebuild builds no ladder; only a Forever walk does, on first need
- anchors: a role resolves to its first KNOWN anchor, with the client's name and range
- anchors: a rank-1 seed resolves to the learned rank, a role with nothing known is nil
- anchors: druid melee follows the form, and has no anchor out of Cat and Bear
- anchors: a secret form or a secret range is no answer
- anchors: a rebuild announces only when a resolved anchor or its range moved
- anchors: a rebuild announces when a band's own spell list resolves to another spell (review D6)
- anchors: every trigger event is registered ifValid and asks for one rebuild
- anchors: CVAR_UPDATE rebuilds for ShowAllSpellRanks only, UNIT_PET for the player's pet only
- anchors: LibRangeCheck's CHECKERS_CHANGED rebuilds while up, and is dropped by the stand-down
- rules: the owner's case: a 35-40 bracket with Auto Shot in range reads AUTO, not OOR
- rules: the dead zone holds only when a shorter check confirms the target is near
- rules: every spell out of range reads OOR, short of beyond's yards too (owner, 2026-11-19)
- rules: no melee spell (a Forever paladin) still reads OOR once the ranged spell is out
- rules: a tier band (the Forever paladin's 5-10 JUDGE) asks its tier's spells, between melee and ranged
- rules: an unlearned anchor falls back to its band's yards, and unknown stays unknown
- rules: a nil or secret answer is no answer: the yards decide, or unknown
- rules: yards that contradict a band's own anchor never paint that band
- rules: a melee true is voided, for every class, when the bracket puts the unit 8 yd or more away
- rules: a melee true is voided while a min-range ranged anchor says true, with no bracket
- rules: a druid's melee band follows the form, and reads its yards out of Cat and Bear
- rules: a friendly spell band reads its anchor's answer on a friendly unit (review D6)
- rules: a ranged anchor with no min range has no dead zone, so a gap band never holds by rule (review D6)
- rules: Range.Near answers each branch: the bracket's proof, then the duel distance (RNG-2)
- rules: one range call per spell per unit per tick, shared by the bands and the chips
- rules: a spell band's own list overrides the class's anchors for its role
- rules: a malformed rule reads as a yard band
- anchors: AnchorFor names the anchor a band asks, its own list's or the role's (the editor's read-out)
- anchors: a talented later seed reaching farther is asked first (Shadow Reach Mind Blast over Smite)
- rules: an unusable anchor passes to the next (Charge in combat, Throw answers)
- anchors: a melee seed reported past 8 yd is no melee anchor (Improved Disrupt)
- rules: a melee true is voided while a buff's override reaches past 8 yd (Aspect of the Eagle)
- rules: a min-range anchor's false inside its min is not OOR (a 5-8 bracket, no gap band)
- rules: every spell out of range beats a yard band's yards (owner, 2026-11-19: Evoker healer NEAR)

### test_spec_reach.lua (7)

- spec reach: the data was made for the spells shipped now
- spec reach: every Retail spec reads out of range right where its main spell stops
- spec reach: a talent that lengthens another spell never moves a spec's edge
- spec reach: no spec's set has a band named for a spell the spec cannot have
- spec reach: a spec with none of its own spells learned asks its class's list
- spec reach: test_sim_ends_where_the_spec_does — a sweep reads each Retail spec out of range where live play does
- spec reach: test_modes_follow_a_spec_change — a spec change redraws Test mode and a held sweep on the new spec's set

### test_ticker.lua (13)

- ticker: test_rate_idle_10hz — out of combat one ticker runs at 10 Hz and re-arms
- ticker: test_rate_combat_20hz — combat restarts the one ticker at 20 Hz, and back
- ticker: test_stops_when_nothing_watched — the last unwatch cancels the ticker
- ticker: it also stops when every watched unit is gone, and an event restarts it
- ticker: test_update_only_on_change — RANGE_UPDATED fires on a change and never on a repeat
- ticker: test_mouseover_revalidated_each_tick — mouseover leaving with no event reads none
- ticker: N watches of one unit cost one range query per tick
- ticker: the unit events refresh their unit; UNIT_PET only for the player
- ticker: Changed sends an unmoved triple again (a new unit behind the token); Refresh does not
- ticker: NAME_PLATE_UNIT_REMOVED sends none for its token at once
- ticker: a range read inside a tick is recorded within ticker.tick, a forced one at top level
- ticker: PLAYER_FOCUS_CHANGED registers only where the client knows it
- ticker: a stand-down cancels the ticker and a stand-up rebuilds it from the watch list

### test_envsetup.lua (6)

- EnvSetup: NS.Meta asks about THIS addon's folder, not its title or its frame prefix
- EnvSetup: NS.Meta degrades to nil when the client exposes no manifest reader
- EnvSetup: NS.Version prefers the TOC over this addon's own constant
- EnvSetup: NS.Version falls back to this addon's own constant
- EnvSetup degraded: an install with no LibKa0s still reads its own TOC
- EnvSetup degraded: a legacy-only surface yields nil, and the dead global is never called

### test_coresetup.lua (8)

- core: the secret seam is the library's, not a private copy
- core: NS.SECRET is the library's sentinel, live and degraded
- core: the perf descriptor names the folder and leaves the close control to the library
- core: NS.Print carries the [RM] tag and survives a secret arg
- core: NS.Print and NS.Util.print are the same object after the AceConsole reclaim
- core: the addon still prints, tagged, with LibKa0s absent
- core: NS.Printf formats its parts into one tagged line, live and degraded
- core: the degraded SafeRegisterEvent isolates a raise and lists the name once

### test_mediasetup.lua (10)

- MediaSetup: NS.Icon answers the vendored path, extensionless
- MediaSetup: an icon the library does not ship answers nil
- MediaSetup: NS.MediaFont answers the vendored face, and an unknown face answers nil
- MediaSetup: the font this addon names is the face the library registers
- MediaSetup: FONT_MONO resolves into the payload, not into this addon's own media/
- MediaSetup: every mark this addon's windows draw is one the library ships
- MediaSetup: every icon CLAUDE.md declares has a file in the vendored copy
- MediaSetup: the seam is handed the FOLDER name, never a frame prefix or a literal
- MediaSetup: the LSM registration happens at file load, not at OnInitialize
- MediaSetup: with no library there is no art, and that is not an error

### test_debuglog.lua (14)

- the console's font resolves through the Media seam to the LibKa0s payload
- the descriptor tells the library the FOLDER name, not just the frame name
- and it takes that folder name from the vararg, not from a hand-typed literal
- the debug flag the library reads and writes is NS.State.debug
- the library-absent stub's SetEnabled acks the new state in one whole sentence
- the library-absent stub's RunDiagnostics prints the one absent line and writes nothing
- NS.Debug is published and reaches the console buffer
- our title and our font reach the descriptor
- the console checkbox the General page renders is wired to this addon
- /rm debug on enables session state
- /rm debug off disables session state
- /rm debug (no arg) toggles the window, not the state
- /rm debug on writes an [Init] summary naming our version, schema and profile
- the console checkbox label the library renders is prose, not its own STRINGS key

### test_debug_displays.lua (8)

- debug: a display's band is one line per change of band, and none for a move inside it
- debug: a band with no range says why: a raise, no answer, a secret
- debug: a spell band names the spell that answered, and beyond the one that refused
- debug: 100 steady reads write nothing, and a flap writes one line and then the last band
- debug: a display hides and shows with the rule that did it, once per change
- debug: no line for a plate's display, a preview or the unlocked placeholder
- debug: turning logging on, and Clear, say each display's band again
- debug: with logging off the trace is never entered, and no timer outlives a stand-down

### test_debug_login.lua (6)

- debug login: an upgrade says one line, after [Init], however many steps it took
- debug login: a step that raises names its error, and a current store says nothing
- debug login: a new character's band set and first displays wait for logging, once
- debug login: no spec yet is said once, and the assignment once it comes
- debug login: the spells asked are said once logging starts, and again only when they change
- debug login: a spell change while the addon is off is owed, and says so once

### test_debug_acts.lua (8)

- debug acts: every band set writer says one line, done or refused
- debug acts: deleting a set names how many displays moved, and the last set is refused
- debug acts: a color dragged through its picker is one line, the color it ended on
- debug acts: a preset, its undo, the first preview and a kept one are one line each
- debug acts: a display made, moved or deleted by hand keeps its line, Reset position has one
- debug acts: a deleted profile is one line
- debug acts: an edit of the spell chips list on the page is one line, with the list it left
- debug acts: with logging off an edit of the spell chips list writes nothing and builds no line

### test_debug_anchors.lua (5)

- debug anchors: a display on its unit's plate says no plate, on it, and refused, each once
- debug anchors: a container on every plate says its first refusal alone, and nothing for plates in and out
- debug anchors: the drag strip's close mark writes the switch it made
- debug anchors: work a fight held says that it ran, and a fight that held nothing says nothing
- debug anchors: with logging off no key is joined and no frame name is looked up for a line

### test_debug_cost.lua (3)

- debug cost: no debug call works for its arguments before the check that logging is on
- debug cost: the scan is falsifiable
- debug cost: a drawing that changes asks the modes nothing for its line while logging is off

### test_debug_refusals.lua (7)

- debug refusals: each refused verb writes one line, and an accepted one none
- debug refusals: the first-run picker held by a fight says so once
- debug refusals: the skin picker says held, queued and shown, once each
- debug refusals: an error caught behind a band set control is in the log, once per error
- debug refusals: a sound that cannot be heard says why once, however often its band is entered
- debug refusals: a mode is one line on and one off, and the lock is said by its own write
- debug refusals: what a settings page or a band set dialog turns down is in the log, once each

### test_slash.lua (19)

- NS.Print survives AceConsole's embed and stays the [RM]-prefixed printer
- bare /rm opens the settings panel through the config verb, not the help index
- /rm help prints the help index: header + one row per command
- unknown verb prints 'unknown command' then the help index
- /rm version prints the addon version (slash-commands-§3)
- /rm list uses the mandated color scheme (slash-commands-§5)
- /rm options is aliased to /rm config (no unknown-command error)
- /rm config in combat refuses with a gray notice (options-ui-§2)
- OpenOptionsPanel logs [Cfg] refused in combat
- the schema CLI's list header the library renders is prose, not its own STRINGS key
- slash verbs: the stub's split agrees with the live dispatcher's over a corpus
- slash verbs: the stub dispatcher's refusals — disabled first, then the perf hold, live verbs never
- slash: test_new_unit_arg — /rm new takes a unit, defaults to target, and refuses one it does not watch
- slash: test_select_by_name — /rm select takes a number or a name in any case
- slash: /rm delete takes a number or a name, asks first, and selects the neighbor
- slash: test_preset_verb — /rm preset confirms, applies, undoes and refuses an unknown key
- slash: /rm bands lists the band sets with the selection marked, and selects one
- slash: a name two band sets or containers share is ambiguous, and selects neither
- slash: /rm pick starts the frame picker for the selected container, whose pick attaches it

### test_slashgate.lua (7)

- /rm enable and /rm disable write the Enable row's OWN path, through the one seam
- /rm disable echoes the stored value in the set shape, and /rm enable undoes it
- the pair is never one-way: the dispatcher still answers while the addon is disabled
- enable and disable hold no state of their own
- a refused `unlock` leaves the lock exactly where it was
- a refused `update` publishes nothing on the bus
- /rm profile <name> switches while the addon is disabled

### test_perf.lua (20)

- debug: the flag still flips and acks with LibKa0s absent
- debug: /rm debug names the missing library instead of erroring
- debug: every member the addon reaches for answers with LibKa0s absent
- perf: the addon loads with LibKa0s absent
- perf: /rm perf explains itself instead of erroring with LibKa0s absent
- every perf step label the library renders is prose, not its own STRINGS key
- Perf: the descriptor hands the library the FOLDER name, not just the frame name
- perf: the addon holds a real LibKa0s-Perf instance, on this addon's latch
- perf: range.get declares its nesting within ticker.tick (performance-§3)
- perf: container.render declares its nesting within ticker.tick (performance-§3)
- perf: container.poll declares its nesting within ticker.tick (performance-§3)
- perf: a steady tick that renders nothing is still recorded, in container.poll inside ticker.tick
- perf: records identify this addon and land in its own global
- perf: the ring is reachable through its own global and nowhere in AceDB
- perf: brackets record nothing while capture is off
- perf: every declared bucket is reached by a real bracket
- perf: suspend unregisters the lifecycle events, and resume restores them
- perf: the suspended state is session-only, never persisted
- perf: the performance panel's title is the bare name (standalone-windows, Title text)
- perf: the slash verb dispatches into the lib

### test_bus.lua (8)

- a receiver on its own target hears a message, then is silent after unregister
- two receivers of one message both fire (no (message,target) clobber)
- a message payload reaches the receiver after the message name
- sending a message with no subscribers is a harmless no-op
- the bus record is LibKa0s-Bus-1.0's, built under the folder name
- the catalog is strict: an undeclared key raises at the call site
- the catalog is exactly the five declared messages, each one prefixed for this addon
- with LibKa0s absent, receivers still get a private working target

### test_layers.lua (5)

- LAYERS names the HUD strata and an ordered level ladder
- no strata literal and no absolute level at any call site
- a range container's root sits in the HUD strata, its fill, border and overlay offset over it
- overlapping range containers stack whole: each root has its own base, a stride apart
- a hand-edited dialog strata draws in the HUD band: the renderer takes only the row's values

### test_launcher.lua (30)

- launcher: Register builds ONE broker object and hands that same object to LibDBIcon
- launcher: LibDBIcon is handed db.global.minimap ITSELF, not a copy
- launcher: Register is idempotent
- launcher: the broker label is the BRAND NAME in plain text
- launcher: the label is not WIRED to the TOC Title, even though both read the same today
- launcher: LEFT-click opens the settings panel, and writes nothing
- launcher menu: each entry reads its state on every open
- launcher menu: Enabled runs the /rm enable and /rm disable handlers themselves
- launcher menu: Locked runs the /rm lock and /rm unlock handlers themselves
- launcher menu: Test mode runs the /rm test handler itself
- launcher menu: Sim mode runs the /rm sim handler itself
- launcher: with no client menu API, right-click falls back to the settings panel
- launcher tooltip: the version is the TOC's, and absent it the title is the label alone
- launcher tooltip: Locked follows the lock on every show, green Yes and red No
- launcher tooltip: disabled, it still draws, says No, and the hints do not change
- launcher: the icon file is the one the TOC names, and is a format the client can load
- launcher: the Minimap button row is stored, global, and says SHOWN
- launcher: the row's get/set invert onto `hide`, and the button follows immediately
- launcher: Reset all settings cannot un-hide the button
- launcher: the General page's Defaults button cannot un-hide the button either
- launcher: /rm get global.minimap.shown reads the row's sense off the stored hide
- launcher: /rm set global.minimap.shown false stores hide = true and hides the button
- launcher: the old CLI spelling global.minimap.hide answers unknown setting
- launcher: the renamed path is not reported missing from the defaults
- launcher: a legacy store keeps its hidden button, and its angle, across the rename
- launcher: with BOTH broker libraries absent, Register reports absent and does not raise
- launcher: Register's state lines wait for logging to be turned on, then land once
- launcher: with logging already on, Register's state line is written at once, and once
- launcher: with LibDataBroker but no LibDBIcon, the plugin exists and the button does not
- launcher: with LibKa0s absent the seam still answers, and still remembers the choice

### test_launcher_skin_entry.lua (1)

- launcher descriptor passes openSkinPicker, which runs the skin verb

### test_modes.lua (36)

- modes: each writer sets its mode, announces once on a change, and a repeat is silent
- modes: test_refuse_in_combat — a start is refused in combat with one gray line, and nothing changes
- modes: test_combat_ends_modes — entering combat ends both modes
- modes: neither mode is ever written to SavedVariables
- modes: /rm test and /rm sim toggle, take on and off, and refuse another word
- modes: the Master controls carry Test mode, then Sim mode, as session rows on the one writer
- modes: Reset all settings ends test mode, and a reset with test mode off says nothing of it
- modes: test_launcher_and_slash_same_handler — the launcher menu is Enabled, Locked, Test mode, Sim mode, each the verb's handler
- modes: test_test_mode_placeholders_all_containers — every enabled container shows a placeholder
- modes: test_preview_end_keeps_the_strip_through_the_fade_out — ending Test mode or a sweep leaves the display's strip on until its fade-out ends, and a live show mid-fade takes it off
- modes: test_unlock_shows_all — unlocked shows every container out of combat, the absent ones on the placeholder
- modes: test_test_strip_on_late_instances — a container or plate that appears during Test mode wears the strip
- modes: test_strip_clears_drag_handle — a strip built while locked docks beyond the handle an unlock shows
- modes: test_strip_on_a_plate — a display on a nameplate wears its docked strip, and nothing raises
- modes: test_sim_strip_and_pinned_panel — Sim mode wears the cyan strip, and its step panel cannot be closed while it runs
- modes: Test mode keeps the ticker reading the placeholder while it is on
- modes: test_preview_chip_matches_live — Test mode and the sweep draw a question-mark chip and a spell the character does not know in the unknown color, a known spell lit
- modes: test_test_mode_draws_the_class_list — Test mode draws the logged-in class's stored list, re-styles on an editor write, and a full list draws 12 chips in one row
- modes: test_sim_sweeps_bands — Sim mode walks 0 to 50 to 0 yd through every band, with sounds
- modes: test_sim_paces_sounds — a sweep plays the band sounds its pace leaves room for, by the container's own delay and interval
- modes: test_sim_shows_unknown — the sweep's last step draws the set's unknown label and color, and every chip reads no answer
- modes: the sweep's run plays on its own timers, and Sim mode off stops it
- modes: Test mode is refused while a sim runs
- modes: test_sim_refused_in_test_mode — every start route refuses a sim while Test mode is on, with one line
- modes: test_sim_refused_in_instance_or_group — a sim start in an instance or a group is refused on every route, Test mode still starts
- modes: NS.Compat.IsInInstance and IsInGroup read the client at call time, plain booleans
- modes: test_sim_box_ticks_for_idle_panel — /rm sim panel ticks the Sim mode box and the launcher entry, and unticking hides the panel
- modes: entering combat stops the sim session and puts the live range back
- modes: /rm sim passes any other word to the simulator's own verbs
- modes: the simulator's seam leaves no Compat member unwrapped
- modes: Sim mode answers band rules from its distance and the anchors' reported ranges
- modes: Sim reads a melee anchor reported at 0 yd as melee reach, and walks through the dead zone (review D6)
- modes: test_sim_draws_the_dead_zone — the shipped sweep draws a 5-8 band after a melee rule (the Forever Hunter's DEAD, the Warrior's CLOSE)
- modes: test_sim_draws_every_shipped_band — the sweep draws every band of every shipped band set, by rule and by yards
- modes: Test mode draws its placeholder band on a set of band rules
- modes: test_no_real_name — Test mode, an unlock and a whole Sim sweep never draw the player's name

### test_sim_start_panel.lua (9)

- sim: the step delay is General > Simulator's, 1 second by default, and reaches the next step
- sim panel: its title is the bare name and the mode word (standalone-windows, Title text)
- sim start panel: a bare /rm sim shows the step panel, pinned
- sim start panel: /rm sim on shows the step panel, pinned
- sim start panel: a typed /rm sim start sweep shows the step panel, pinned
- sim start panel: the Master controls Sim mode box shows the step panel, pinned
- sim start panel: the launcher's Sim mode entry shows the step panel, pinned
- sim start panel: the panel's own Start row shows the step panel, pinned
- sim start panel: a Restart after the player hid the panel shows the step panel, pinned

### test_sample_names.lua (2)

- sample names: no sample person's name outside tests/ and libs/; the library is the one source
- sample names: the scan sees a planted name, and passes the allowed word

### test_optionssetup.lua (16)

- the live and degraded builds veto exactly the same rows from Reset All
- Reset All resets a sessionOnly row and fires its onChange once, on both builds
- the degraded Reset All with no AceDB writes the session row and logs nothing
- the degraded stub publishes LSMValues, the one member reached at file load
- the degraded stub publishes the five composers, hollow
- the degraded stub answers LibKa0s v1.77.0's four members inert
- the degraded stub answers LibKa0s v1.78.0's and v1.79.0's skin members inert
- the degraded stub answers OptionsCompose minor 11's ResetAllTooltip with the tail alone
- the degraded stub answers OptionsCompose minor 15's PositionBlock with no rows and an inert hook
- the degraded stub keeps no private copy of the library's layout constants
- PARENT_TITLE reaches the library through the descriptor, not the namespace
- the Profiles page SHOWS the container AceConfigDialog fills, even a pooled (hidden) one
- General's Reset all settings tooltip says it is the same act as Profiles -> Reset Profile
- the Options descriptor tells the library the FOLDER name
- and the Options descriptor takes that name from the first vararg, not a literal
- the id-list help mark ships: v1.85.0 owes info on every consumer's line

### test_realpages.lua (8)

- the Profiles page self-skips when AceDBOptions is unavailable
- the main page's About content renders on its first OnShow
- re-rendering the About page replaces its body rather than stacking a second copy
- the General page registered a real Blizzard subcategory at build time
- first OnShow builds the General Defaults button, with the collection's reset tooltip
- the General page's Defaults tooltip says what the page reset restores and keeps (options-ui-§12, §13)
- the General page draws Master controls first, then Simulator, Window, Presets, and the Skin tab last
- the General page is covered in combat on the sidebar path, and the window stays open (options-ui-§2)

### test_settings_containers.lua (27)

- settings: surface parity — every Containers and Band sets row answers /rm get and /rm set, through its registry's writer
- settings: surface parity — every Containers row is drawn on its rail entry's tab
- settings: test_container_paths_get_set — /rm set container.unit focus changes the selected container
- settings: a band-set reference reads 0 for none, and 0 writes nil back
- settings: with no container, a container. write is refused with how to make one
- settings: no selection reads the first container, and the selection never outlives its container
- settings: deleting the selected container selects its neighbor, not the first
- settings: test_sounds_section_hidden_for_nameplates — the General tab draws no Sounds subsection for a nameplates container
- settings: test_general_tab_order — Enable leads alone, then Name and what it tracks, Visibility, Sounds
- settings: the Containers page draws the banner with New container, and New selects what it made
- settings: Delete container… confirms first, and the confirm deletes the one it named
- settings: the Containers Defaults button restores the entry on screen, for the selected container only
- settings: test_open_in_combat_refused — opening a page in combat is refused with the gray line, and a shown page is covered
- settings: every rail entry is one page key, and every Containers row names a template field
- settings: test_element_order_paths_get_set — /rm get|set container.elements.order reads and moves the selected container's elements
- settings: the Display entry's Layout tab draws the element order as a drag list, and a drop writes through the writer
- settings: test_element_tick — the tick turns an element on at the end of the drawn ones, the cross off at the head of the rest
- settings: the element order list leaves its slot before the next render clears it, and is bound again, not rebuilt (options-ui-§18, LibKa0s#161)
- settings: test_position_rows — each attach mode reads as AuraMaster's: its anchor point, this container's, then X and Y
- settings: test_element_order_dot — the element order list calls the indicator Dot
- settings: test_plate_part_and_level_rows — Attach to part opens On the nameplate wherever it shows; Frame level sits under Attach to in every mode
- settings: test_frame_name_row — Frame name is drawn only on the unit frame, with a custom frame chosen
- settings: test_element_tick_tip — the tick's tooltip is owned by the tick, one line in gtip.value, placed
- settings: test_element_tick_tip_owner — leaving the tick leaves another frame's tooltip up
- settings: test_layout_tab_order — Arrangement, then Size and opacity, then the element order; Width and Height only for Fixed size
- settings: the Layout tab has no flush note (the element order's note over its drag list)
- settings: the General tab has no flush note (the Sounds note over the acts)

### test_settings_containers_display.lua (23)

- settings: Display > Frame > Border ends with Border opacity, a percent slider after the color pair
- settings: test_display_tabs — Display carries Layout, Frame, Number, Text, Dot and Spell chips; the rail has no Indicator
- settings: test_label_tab — the Text tab's Caption block, in order: show, text, position, align, gap, the Caption font block
- settings: test_label_tab_rows — the Caption rows' controls, Align's shownWhen and the /rm set round trip
- settings: test_dot_style_row — the Style row is a dropdown in the schema, reached by /rm set, hidden for Bar and Spell icon
- settings: test_dot_style_tiles — the Dot tab draws a tile per style in the stored shape, and a click writes the style
- settings: the style tiles gray in place while Show dot is off, and a click then writes nothing
- settings: test_dot_style_tiles_off — for Bar and Spell icon the Style subsection is not drawn
- settings: test_dot_style_tiles_scope — stock while Ignore settings panel is on, the skin's with it cleared, live
- settings: the style tiles are handed back before the next render clears the scroll
- settings: test_dot_style_tiles_paint — the stored style is the picked tile, tinted as the dot draws, the dot's art for Bar and Spell icon
- settings: test_dot_style_tiles_refresh — a Shape or color write repaints the tiles in place, a move to or from Bar redraws the tab
- settings: test_dot_style_tiles_onrelease — a release the page does not see still takes the tiles off their slot
- settings: test_dot_shape_row — the Shape row offers the seven shapes, Bar and Spell icon, and /rm set takes the new ones
- settings: test_number_text_tab_order — Show number leads, Reading holds the join; Uppercase closes the band label's Font run
- settings: test_display_order_unique — no two rows of a Display tab share an order (S-3)
- settings: test_dot_tab_order — Show dot leads, then Shape and size, Style, Color
- settings: test_spell_list_editor — the Spell chips tab lists the class's seeds, and a drag stores the class's own list through the writer
- settings: test_spell_list_pool — the spell list is LibKa0s-Widgets' ReorderPool, bound again on a repaint, never rebuilt (LibKa0s#161)
- settings: test_spell_list_remove_add_defaults — remove, add by ID, and Use class defaults return to the seeds
- settings: test_spell_chips_tab_names_the_sweep — the Spell chips tab draws a note naming /rm sim, above the Spell list
- settings: test_spell_list_unknown_row — a stored spell this client cannot name is listed as unknown, with its ID
- settings: test_spell_list_paths_get_set — /rm get|set container.elements.spells.list reads the chips and stores the class's list

### test_settings_words.lua (9)

- settings words: every drawn Containers and Band sets row says its default once
- settings words: the tails follow the default, and a blank default is said in words
- settings words: Hide with no unit shows for a single unit only
- settings words: Sound channel, delay and interval gray while Play band sounds is off
- settings words: each Display element's rows gray while its own switch is off, swatches aside
- settings words: Font shadow keeps its own gray under Use the skin's shadow
- settings words: Number and text on one line grays until both elements are on
- settings words: Band tint opacity shows only while the background's Color from is Band color
- settings words: the Display rows' defaults and tails read in the standard's order

### test_settings_bandsets.lua (31)

- bandsets: test_bandset_paths_get_set — /rm set bandSet.matchBy changes the selected band set
- bandsets: SetBand moves an edge and the next band follows; an edge that would leave no width is refused
- bandsets: AddBand splits the open-ended band, RemoveBand closes the gap, and the last band stays
- bandsets: SetField refuses what is not a band-set field, and the name is Rename's
- bandsets: deleting the selected band set selects its neighbor and moves its containers to the default
- bandsets: the Band sets page draws General and Bands, and the editor's controls reach the writers
- bandsets: Defined by writes the band's rule, and a spell band gets a role from its place
- bandsets: a spell band's Role and Spell IDs write its rule; a bad list is refused
- bandsets: the read-out names the anchor in use and its reported range, or the fallback yards
- bandsets: the Bands tab draws the rule controls, Fallback on rule bands, and the rule in each heading
- bandsets: a rebuild that moves an anchor redraws the page (the read-out)
- bandsets: the Bands tab lists every band on a rail and draws only the selected band
- bandsets: a rail click selects its band, and the selection survives a redraw
- bandsets: removing a band selects its neighbor, and Add band selects the new band
- bandsets: an edge change keeps the selected band, and a band the set lost is clamped
- bandsets: switching band set resets the band selection to band 1
- bandsets: the header holds the picker and New, Duplicate and Delete band set and Copy bands from; General has none
- bandsets: the header is O.PageHeader's own Flow group, shown, and released one render late
- bandsets: the header's acts reach Duplicate, Delete and the dialogs' call sites
- bandsets: the picker lists your sets, then the class presets, then the general ones, under group rows
- bandsets: a group row picks nothing, a preset is viewed, and one of your sets ends the view
- bandsets: a modified set is tagged, and the origin line names its preset, the change and Restore
- bandsets: a viewed preset draws read-only: every control disabled, New alone enabled
- bandsets: Use this preset and Copy into a set of mine open their dialogs with the preset
- bandsets: /rm set bandSet.*, /rm reset bandSet.* and Defaults refuse while a preset is viewed; /rm bands ends the view
- bandsets: test_general_tab_order — Name and matching, the Used by readout under it, then Unknown range
- bandsets: the Defaults tooltip points to Restore for the bands
- bandsets: the picker's group rows draw larger and flush left, with no band behind them
- bandsets: a group row that fails to undress still goes back to AceGUI's pool
- bandsets: your sets made from a class preset read in that class's color; the rest stay plain
- bandsets: the general presets read in colors of their own, apart from every class's and each other's

### test_settings_bandset_dialogs.lua (14)

- bandset dialogs: one companion window, modal and on Escape's list, closed by Cancel
- bandset dialogs: New starts from your class's preset, named after it and made unique
- bandset dialogs: New's name follows the start until it is typed in
- bandset dialogs: New makes a blank set, a copy of one of yours, or the preset Use this preset names
- bandset dialogs: Copy bands from copies into the current set from your others, then every preset
- bandset dialogs: Copy with Sounds on enter off keeps each band's sound by its place
- bandset dialogs: Copy into a set of mine asks for the target and keeps the source off it
- bandset dialogs: Restore lists the differences, eight at most, then restores behind Keep my sounds
- bandset dialogs: Restore refuses a set with no preset
- bandset dialogs: a difference reads as its band, its field and both sides
- bandset dialogs: /rm bands undo puts back what a Copy replaced, and only that set
- bandset dialogs: Undo follows a Restore, refuses a deleted set and is forgotten on a profile change
- bandset dialogs: /rm bands lists undo in its help line
- bandset dialogs: Add band and Remove band share one row; Remove leaves the band's controls

### test_settings_presets.lua (24)

- presets: test_preset_apply_confirms — Apply asks first when there is something to replace, and Undo puts it back
- presets: an empty profile applies at once, with nothing to confirm
- presets: test_first_run_picker_once — the picker shows once per profile, marks it seen as it shows, and waits out combat
- presets: the picker opens unlocked in test mode, a pick previews, and Not now restores
- presets: the picker's title carries no brand (standalone-windows, Title text)
- presets: the picker's Apply asks over the player's containers, keeps the pick and locks
- presets: test_picker_lists_six — the picker's dropdown offers the six presets, each pick previewed with its blurb
- presets: test_picker_previews_on_empty_profile — a picker over an empty profile puts Simple on screen as it opens
- presets: Apply over an empty profile keeps the pick at once; with no pick it keeps what is there
- presets: taking the picker down offers no skin picker and restores; a replaced profile is not restored
- presets: Escape is the player's close; the settings mark closes it and opens General > Presets
- presets: the close mark closes as Not now does, even on a first run over an empty profile
- presets: combat starting restores a preview, and a pick in combat is refused
- presets: a profile change while the picker is up shows only the new profile's preset picker
- presets: a /rm preset opened and closed before the idle moment is not followed by the first-run picker
- presets: with no showing before the idle moment, the idle job shows the first-run picker
- presets: [TS-1] the preset picker never opens under a running sweep; the first-run one waits for its stop
- presets: [TS-2] a picker opened over Test mode leaves it on at its close
- presets: [TS-2] a picker opened over the skin picker's preview turns Test mode off at its close
- presets: test_presets_tab_five — the Presets tab draws the five cards with Apply and the Undo button
- presets: SETTINGS:move:general/presets — the tab draws six headings, the cards', and none over Undo
- presets: the Presets tab has no flush note (each card's last item line over its Apply button)
- presets: test_unlock_with_nothing_says_so — /rm unlock on an empty profile points at /rm preset; with containers it shows them
- presets: the picker dropdown's selected row stands off its plain rows, under every skin walked

### test_settings_refuse_combat.lua (5)

- refuse combat: Delete container's Yes in combat deletes nothing, and out of combat deletes
- refuse combat: /rm delete is a slash verb and keeps its own rule, its Yes acts in combat
- refuse combat: Delete band set's Yes in combat deletes nothing; its press in combat opens nothing
- refuse combat: Reset all settings' Yes in combat resets nothing
- refuse combat: the Presets tab's Apply, accepted in combat, applies nothing; /rm preset keeps its rule

### test_fade.lua (22)

- fade: the General page's Window tab carries the library's fade rows, on the profile at 0.2 s
- fade: the Window tab is the strip's third, after Master controls and Simulator and before the host tabs
- window tab: SETTINGS:move:general/window — Fade windows and displays leads, then the durations, then the scale
- fade: the addon registers its profile with the fader, read at every show and hide
- fade: /rm set general.fadeOut writes the profile, and holds it within the slider's 0 to 1 s
- window tab: Tool window scale is the fourth row, 0.5 to 2, default 1
- window tab: a new Tool window scale reaches the open debug console at once
- window tab: Tool window scale's tooltip names this addon's own tool windows and Master scale
- window tab: a composed row's tooltip says its default once
- fade: a screen container shows and hides through the fader, at its resting opacity
- fade: a container fades out and in over the configured time, and a show mid-fade reverses it
- fade: Fade windows and displays off, or a 0 s duration, shows and hides at once
- fade: a container released mid-fade (disable, delete, stand-down) finishes its fade before it is parked
- fade: an All nameplates stand-in fades out when the preview or the unlock ends, and a restart mid-fade brings the same one back
- fade: Test mode, a sweep and the unlock each reverse a container's fade-out from its alpha when pressed again mid-fade
- fade: a per-plate instance is not routed (a pooled frame that follows its plate, C8)
- fade: the preset picker fades in and out, and its own close is not read as Escape
- fade: /rm preset during the picker's fade-out reverses it rather than hiding it
- fade: the picker's buttons do nothing while it fades out
- fade: the close mark during the picker's fade-out is not a second close
- fade: the band set dialog fades in and out, its body released at the real Hide
- fade: opening a band set dialog during the fade-out reverses it

### test_skinsetup.lua (12)

- Skin seam: the owner is the folder name, and NS.Skin is its facade
- Skin seam: the read answers the client's default skin before the profile store exists
- Skin seam: the skin row's values are every registered skin, in the library's order
- Skin seam: /rm set refuses a skin that is not registered and applies one that is
- Skin seam: another addon's copy to every Ka0s addon repaints RangeMaster once
- Skin seam: a whole apply carries the stored exceptions and overrides with the skin
- Skin seam: the outline row offers the library's three modes, in its order
- Skin seam: the write seam stores media.outline, and leaves it alone when it is nil
- Skin seam: /rm set skin.outline applies the mode live and refuses an unknown one
- Skin seam: /rm set reaches an exception and an override, each only its own half
- Skin seam: a profile switch applies the new profile's skin, and back
- Skin seam: a profile switch applies the new profile's Font outline, and back

### test_skin_picker.lua (18)

- Skin picker: the spec names this owner, its seams, General's Skin tab, and the unlock eye
- Skin picker: an unseen profile shows it; a seen one does not
- Skin picker: it shows after login, from addon:OnEnable's idle job, never in the login frame
- Skin picker: in combat a start waits for PLAYER_REGEN_ENABLED, once
- Skin picker: a held start is dropped by HideSkinPicker
- Skin picker: never while the addon is switched off
- Skin picker: a new profile and a reset profile show it again
- Skin picker: the General page's Defaults keeps it seen, while the skin rows beside it reset
- Skin picker: the title is Choose a skin, the name line names this addon, and the eye shows
- Skin picker: the player's close marks it seen; this addon's own hide does not
- Skin picker: a new profile's picker closed with no choice leaves the client's default skin
- Skin picker: a profile that has seen it takes a shown picker down, unmarked
- Skin picker: the stand-down takes the picker down, unseen
- Skin verb: the row sits right after config, with the library's help words
- Skin verb: /rm skin shows the picker on a profile that has closed it
- Skin verb: in combat every call prints the library's gray line and shows nothing
- Skin verb: refused while the addon is disabled, and no picker shows
- Skin verb: without the library's picker the verb prints the library-absent line

### test_skin_picker_preview.lua (9)

- Skin preview: the spec hands the picker spec.preview in test mode
- Skin preview: opened with Test mode off, Test mode turns on through the one writer
- Skin preview: the eye toggles Test mode
- Skin preview: closing by the close control turns off the Test mode it turned on
- Skin preview: closing by Escape turns off the Test mode it turned on
- Skin preview: closing by Apply turns off the Test mode it turned on
- Skin preview: closing by HideSkinPicker turns off the Test mode it turned on
- Skin preview: a Test mode already on is left alone by the close
- Skin preview: the eye in combat starts nothing, and the close undoes nothing

### test_glyphs.lua (1)

- glyphs: display strings use only characters every shipped skin face draws

### test_icon_rule.lua (3)

- icon: the crop seam is Core's own, 0.08 a side
- icon: a degraded install crops game icon art 0.08 and draws the rest whole
- icon: no hand-written crop is left in the addon's own Lua

### test_locale.lua (4)

- locale: every L[...] subscript in the source is defined in enUS.lua
- locale: every key enUS.lua defines is used somewhere in the source
- locale: no key is defined twice in enUS.lua
- locale: every enUS value is its own key, so the English build shows the source string

### test_docs.lua (8)

- README.md carries no angle-bracket argument placeholders
- README.md carries ## Reporting a bug with the standard's text, placed and pointed at
- README.md carries no numbered list
- every Tier 2 documentation-map row agrees with docs/
- docs/smoke-tests.md carries a non-English-client section
- README.md's H1 is `# <Name> (<Clients>)`, the brand without Ka0s and its clients
- docs/midnight-quirks.md carries the vendored client-quirks block, then its own section
- docs/forever-quirks.md carries the vendored forever-quirks block, then its own section

### test_prose.lua (16)

- prose: no authored file carries a British spelling from localization-§5's published list
- prose: the gate carries localization-§5's two lists whole, and nothing of its own
- prose self-test: the carve-out suppresses the named generated folder, and only it
- prose self-test: a path the carve-out does not name is not covered by one that looks like it
- prose self-test: a carve-out that is not a set of path strings is a failure, not a silence
- prose self-test: a TOC's file lines are read as paths, and its directives and comments are not
- prose self-test: a .pkgmeta's ignore block is read, and the keys around it are not
- prose self-test: an ignore entry covers a path exactly, by folder, and by wildcard
- prose self-test: the carve-out admits a generated dump and refuses a file the TOC loads
- prose self-test: a waiver-file exclusion meets the same two refusals as the carve-out
- prose self-test: each list is refused on the matching rule its own scan uses
- prose self-test: the scan and the refusals read the added exclusions through one reader
- prose self-test: a narrowing is refused by what it suppresses, not by how it is written
- prose self-test: the disclosure names what each entry suppressed, and says when it is bounded
- prose self-test: the seed-research, test-sim and settings-rework bundles are skipped, docs/testing.md is not
- prose self-test: a malformed waived is a failure, not a silence

### test_surface_parity.lua (15)

- parity: the Core stub publishes everything core/CoreSetup.lua publishes live
- parity: the DebugLog stub carries the whole live surface
- parity: the Options stub carries every helper the degraded build can reach
- parity: the Slash stub carries every dispatcher member the addon calls
- parity: the Slash stub's DISABLED_LINE_FORMAT copy is the library's, byte for byte
- parity: the Launcher stub carries the whole live surface
- parity: the Bus stub carries the library's whole surface
- parity: the Schema stub carries the library's lib-level surface
- parity: the Schema stub's instance carries every member of a live instance
- parity: the Perf stub carries every Perf member the addon reaches
- parity: the Lifecycle stub carries the whole live surface
- parity: the Pool stub carries the library's whole surface
- parity: the degraded Skin facade answers every name the live facade carries
- parity: the Skin seam publishes the same NS members on both paths
- parity: the Compat seam carries the major's surface, less what it does not wire

### test_vendor_sync.lua (3)

- libs/LibKa0s is the LibKa0s release CLAUDE.md says this addon bundles
- tests/_kit is the test kit that shipped with that release
- the automated-test runner is recorded executable (100755)

### test_lintconfig.lua (4)

- lintconfig: .luacheckrc sets no top-level ignore
- lintconfig: .luacheckrc switches no warning class off wholesale
- lintconfig: every files[...] ignore is narrowed to a file or a name
- lintconfig: no source file carries a bare inline luacheck ignore

### test_events.lua (3)

- events: the session rejected list exists and starts empty
- events: one unknown lifecycle name costs only itself, and is listed once
- events: the registered set is exactly the one lifecycle list

### test_disabled.lua (22)

- disabled 1: the enabled addon registers something to stand down from
- disabled 2: the hold follows the STORED path, read when the addon comes up
- disabled 3: writing the enable path leaves NOTHING registered
- disabled 4: no timer, ticker or OnUpdate is left armed, and both preview modes end
- disabled 4: a skin notice owed through combat leaves nothing armed and writes nothing
- disabled 4: Escape on a frame pick, then a disable in the same frame, leaves nothing armed
- disabled 5: every frame the enabled addon drew is hidden
- disabled 5: a preview mode cannot be started while disabled, so nothing can be shown
- disabled 6: every baseline event, fired anyway, reaches its handler and writes, prints and shows nothing
- disabled 6: the one-way hooks, fired while disabled, write, print and show nothing
- disabled 6: the first-run job, run at its idle moment while disabled, writes, prints and shows nothing
- disabled 7: every reserved verb answers, and only a feature verb refuses
- disabled 7: a refused feature verb reaches no write seam
- disabled 7: under the perf hold alone a feature verb answers the capture line, not the enable one
- disabled 8: the left click opens the panel; the menu grays the rest and still re-enables
- disabled 9: re-enabling restores the registration set, from the settings as they are NOW
- disabled 9: a range display made while disabled is the one the stand-up rebuilds
- disabled 9: a bus subscription comes back once, and reaches its receiver once
- disabled 10: releasing one hold does not stand up an addon the other still holds down
- disabled 10: the perf hold is session-only and the disabled hold is the stored path
- disabled 10: a disabled hold taken in combat and released after it stands up out of combat
- disabled 10: a perf hold taken in combat and released after it stands up out of combat

### test_diagnostics.lua (12)

- diagnostics: the report carries every section's facts, and no section fails
- diagnostics: stood down, the events section says so rather than listing nothing
- diagnostics: the row sits straight after debug and its text is routed through NS.L
- diagnostics: the sections change nothing, and the run only turns logging on
- diagnostics: the ticker section names the watched units and counts forced refreshes
- diagnostics: the session's rejected events are folded into the report
- diagnostics: an over-cap report ends in the truncated line, then the end marker
- diagnostics: the chat line is ours to localize and names the line count
- diagnostics: with the library absent both forms print the one absent line
- diagnostics: the displays section says what each one shows and why, and reads no range for it
- diagnostics: the band sets section names the class, the spec, each set's bands and the spells
- diagnostics: stood down, the displays and band sets sections still answer

### test_open_timing.lua (5)

- open timing: the preset picker's open, a pick and its close are each timed
- open timing: the band set dialog's open is timed
- open timing: the Containers and Band sets pages time every draw
- open timing: the first draw is judged as an open, every later one as a transition
- open timing: diagnostics carry a timing section, and the long-frame watch is armed

### test_diagnostics_contract.lua (9)

- diagnostics contract: both forms run the report
- diagnostics contract: the debug word is matched in any case
- diagnostics contract: both markers carry the brand and the end counts the report
- diagnostics contract: the report appends after what the console already holds
- diagnostics contract: the report lands with logging off and turns it on for the session
- diagnostics contract: an addon that opts out lands the report and leaves logging off (skipped: this addon keeps the default (Kit.diagnostics.enablesLogging is not false), so its report turns logging on; the case above holds it)
- diagnostics contract: with logging already on, the report writes no second enable line
- diagnostics contract: both forms run while the addon is disabled
- diagnostics contract: no other name runs the report

### test_eol.lua (2)

- eol: every tracked file carries the terminator .gitattributes declares for it
- eol: .gitattributes is line-endings-§5's canonical body for this repo kind

### test_layout_cap.lua (13)

- layoutcap: every authored file over the 1500-line cap is named in the census
- layoutcap: no census row outlives the breach it records
- layoutcap: every over-cap census row carries one of layout-§1's three terminal states
- layoutcap: the census and the exempt set agree about which paths were exempted
- layoutcap: an empty census is written as a result rather than left standing empty
- layoutcap self-test: the parser reads the census nested under the register, and stops there
- layoutcap self-test: a census outside its register, or at the wrong level, is not read
- layoutcap self-test: an over-cap file missing from the census is reported, and an exempt one is not
- layoutcap self-test: a census row that outlives its breach is reported
- layoutcap self-test: an over-cap row that names no terminal state is reported
- layoutcap self-test: the census and the exempt set are held to naming the same paths
- layoutcap self-test: a census that states nothing is told apart from one that states none
- layoutcap self-test: the exempt set takes folders as well as paths

### test_lizard_sighted.lua (9)

- lizard sighted: every hazard lizard loses a function over is neutralized
- lizard sighted: fields, strings, comments and look-alike names come through unchanged
- lizard sighted: a method definition is rewritten to its dot form with self
- lizard sighted: no line is added or removed, CRLF included
- lizard sighted: a multi-line loop header keeps its line count
- lizard sighted: countFunctions counts the keyword, not strings, comments or longer names
- lizard sighted: listedCounts reads the per-file table, once per file
- lizard sighted: parity names every file whose counts differ, and only those
- lizard sighted: lizard lists every function of a hazard fixture once it is sanitized

### test_skin_values.lua (3)

- skin values: every host row carries its file, substring, why and a cause id or kit row category
- skin values: no typed value outside the kit's categories and the host's rows
- skin values: the check is falsifiable, a planted value of each shape is reported

### test_skin_switch.lua (20)

- skin switch: the check is falsifiable, a surface that redraws a literal is reported
- skin switch: the check is falsifiable, a bar whose texture never moves is reported
- skin switch: the debug console changes
- skin switch: the debug console changes with the Scope ignored
- skin switch: the perf panel changes
- skin switch: the perf panel changes with the Scope ignored
- skin switch: a range container's number changes
- skin switch: a container's caption changes
- skin switch: a container's Text element (Fixed) changes
- skin switch: a container's dot (Fixed) changes
- skin switch: a container's Bar dot changes
- skin switch: a container's Bar dot changes with the Scope ignored
- skin switch: a container's border and background (Fixed) changes
- skin switch: a container's spell chips changes
- skin switch: a container's spell chips changes with the Scope ignored
- skin switch: the preset picker changes
- skin switch: the preset picker changes with the Scope ignored
- skin switch: the frame picker's overlay changes
- skin switch: the frame picker's overlay changes with the Scope ignored
- skin switch: the Dot tab's Style tiles changes

### test_client_globals.lua (3)

- client globals: no call of a global a client lacks
- client globals: every allowlist row has a reason and a finding to excuse
- client globals: the check is falsifiable, a planted bare call is flagged for both clients

### test_toc_paths.lua (2)

- toc paths: every core/modules/settings path a TOC comment names exists
- toc paths: the check is falsifiable, a planted stale path fails and a live one passes

### test_foreverdb_loads.lua (3)

- foreverdb loads: no addon code loads ForeverDB, ForeverDB_Full or ForeverDB_Locales itself
- foreverdb loads: every allowlist row has a path, a reason and a load to excuse
- foreverdb loads: the check is falsifiable, a planted load is flagged and a comment is not

## Totals

| Suite | Cases |
|-------|------:|
| test_loadorder.lua | 16 |
| test_schema.lua | 36 |
| test_database.lua | 32 |
| test_bandsets.lua | 40 |
| test_bandset_choice.lua | 29 |
| test_container_manager.lua | 20 |
| test_presets.lua | 17 |
| test_seed.lua | 12 |
| test_number_format.lua | 6 |
| test_container_render.lua | 46 |
| test_container_art.lua | 2 |
| test_container_caption.lua | 20 |
| test_container_layout.lua | 1 |
| test_anchors_screen.lua | 26 |
| test_anchors_frame.lua | 25 |
| test_anchors_nameplate.lua | 32 |
| test_anchors_cursor.lua | 7 |
| test_anchors_mockplate.lua | 6 |
| test_visibility.lua | 11 |
| test_sounds.lua | 15 |
| test_compat.lua | 14 |
| test_range.lua | 60 |
| test_spec_reach.lua | 7 |
| test_ticker.lua | 13 |
| test_envsetup.lua | 6 |
| test_coresetup.lua | 8 |
| test_mediasetup.lua | 10 |
| test_debuglog.lua | 14 |
| test_debug_displays.lua | 8 |
| test_debug_login.lua | 6 |
| test_debug_acts.lua | 8 |
| test_debug_anchors.lua | 5 |
| test_debug_cost.lua | 3 |
| test_debug_refusals.lua | 7 |
| test_slash.lua | 19 |
| test_slashgate.lua | 7 |
| test_perf.lua | 20 |
| test_bus.lua | 8 |
| test_layers.lua | 5 |
| test_launcher.lua | 30 |
| test_launcher_skin_entry.lua | 1 |
| test_modes.lua | 36 |
| test_sim_start_panel.lua | 9 |
| test_sample_names.lua | 2 |
| test_optionssetup.lua | 16 |
| test_realpages.lua | 8 |
| test_settings_containers.lua | 27 |
| test_settings_containers_display.lua | 23 |
| test_settings_words.lua | 9 |
| test_settings_bandsets.lua | 31 |
| test_settings_bandset_dialogs.lua | 14 |
| test_settings_presets.lua | 24 |
| test_settings_refuse_combat.lua | 5 |
| test_fade.lua | 22 |
| test_skinsetup.lua | 12 |
| test_skin_picker.lua | 18 |
| test_skin_picker_preview.lua | 9 |
| test_glyphs.lua | 1 |
| test_icon_rule.lua | 3 |
| test_locale.lua | 4 |
| test_docs.lua | 8 |
| test_prose.lua | 16 |
| test_surface_parity.lua | 15 |
| test_vendor_sync.lua | 3 |
| test_lintconfig.lua | 4 |
| test_events.lua | 3 |
| test_disabled.lua | 22 |
| test_diagnostics.lua | 12 |
| test_open_timing.lua | 5 |
| test_diagnostics_contract.lua | 8 |
| test_eol.lua | 2 |
| test_layout_cap.lua | 13 |
| test_lizard_sighted.lua | 9 |
| test_skin_values.lua | 3 |
| test_skin_switch.lua | 20 |
| test_client_globals.lua | 3 |
| test_toc_paths.lua | 2 |
| test_foreverdb_loads.lua | 3 |
| Skipped | 1 |
| **Total** | **1082** |
