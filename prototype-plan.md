# The Blank Atlas / 空白の地図帳 — Playable Prototype Plan

Status: Godot and prototype scope approved by Jia on 2026-12-12.

## Prototype goal
Prove the core loop in 15-20 minutes of play: **explore a diorama place, follow a spirit clue, befriend a spirit, restore part of the atlas, and feel the town change.** If that loop is charming, the full game is worth building. If it is not, we learn cheaply.

## Recommended engine
**Godot 4 (GDScript), Compatibility renderer.**

- Free and open source under MIT, with no licensing fees or royalties.
- Strong 2D tools, scenes/nodes that suit diorama layers, and exports to desktop and web for easy testing.
- Japanese text is handled with proper CJK fonts and a localisation table from day one.
- Runs on this Linux machine headlessly for builds; Jia plays the exported build or web version.

Alternatives considered: RPG Maker (fast for classic JRPG menus, but restrictive for diorama exploration and custom atlas mechanics), Unity (powerful, heavier, licensing/account overhead), Phaser/web-only (easy sharing, weaker long-term game tooling).

## Scope: in
1. **Title screen EN/JA** with language toggle, New Game / Continue / Settings.
2. **Approved opening scene** in painterly dialogue, with the first player choice, in English and Japanese.
3. **Diorama exploration:** Brinewick harbour path to the lighthouse. Walk, examine objects, talk to Mrs. Wen, collect 5 small items (shells, recipe card, memory ink, etc.).
4. **Light exploration encounter:** a shy tide spirit hides in fog pools; use Ember/Hidane's lantern and restored path marks to reveal and calm it. No battle screen.
5. **First collection:** befriend the tide spirit; spirit journal entry unlocks in EN/JA.
6. **Atlas restoration:** survey the lighthouse, redraw the harbour route, watch the pale unfinished village gain colour and detail, hear the bell, and see Mrs. Wen remember one new detail.
7. **Save/load** and a short end card: “Prototype complete — the lighthouse has a name again.” / 「試作版おわり――灯台に、名前が戻った。」

## Scope: out (for now)
- Full turn-based battle system (only a menu mock or one scripted guardian beat if time allows).
- Party members beyond apprentice + Ember/Hidane.
- More than one region, shops, crafting, voice acting, or online features.
- Final art for every asset. Prototype uses a small set of hero assets plus clean placeholders in the final style.

## Player journey (15-20 minutes)
Title (EN/JA) -> opening dialogue -> harbour path exploration -> examine soup bowl / bakery / ferry bell -> fog-pool light encounter -> befriend tide spirit -> climb lighthouse (third-step joke pays off) -> survey point -> atlas restoration cut-in -> return to village, one NPC change, journal update -> end card.

## Systems to build
- Movement and interaction in layered 2.5D diorama scenes.
- Dialogue system with choices, speaker names, and EN/JA text table.
- Objective tracker in both languages.
- Inventory of simple collectibles and memory ink counter.
- Spirit journal with silhouette -> revealed entry.
- Atlas screen with blank -> restored route state.
- Save/load, settings for language, text speed, and music/SFX volume.

## Asset list and quota plan
Use existing samples first. New hosted generation only for hero assets, batched as sheets where possible.

- Already have: title art basis, diorama sample, painterly dialogue sample, combat samples, dialogue mock.
- Needed: apprentice walk/idle sprite sheet, Ember/Hidane sprite sheet, Mrs. Wen portrait, tide spirit design, harbour path background layers, lighthouse interior/exterior, fog effect, item icons (one sheet), UI frame.
- Hosted Muse Image: character/spirit hero designs and style-critical sheets, sliced locally.
- Local model: prop variants, background drafts, icon variations, and iteration.
- No text baked into art; all text rendered by the engine for EN/JA.

## Bilingual implementation
- One text table with keys, EN and JP columns, checked against `bilingual-glossary.md`.
- Language toggle on title and pause menu; switching mid-scene must not break dialogue state.
- CJK font with Japanese glyphs; test text-box fit with the longest EN and JP lines.
- Ember/Hidane jokes written by function in each language.

## Milestones
1. **Greybox:** movement, dialogue, language toggle, objective, save/load with placeholder art.
2. **First playable:** opening scene + harbour path + light encounter + journal + atlas restoration.
3. **Art pass:** replace placeholders with hero assets in the locked styles.
4. **Polish pass:** music/SFX placeholders, transitions, text-fit checks EN/JA, bug fixes.
5. **Playtest:** Jia plays start to finish in both languages; note every moment of confusion or delight.

## Acceptance tests
- A new player finishes in 15-20 minutes without developer help.
- The player can explain the premise after the opening: places exist, the map forgot them, spirits restore them.
- The player smiles or comments at least once at Ember/Hidane.
- The restoration moment feels like a reward, not a menu change.
- EN and JP versions both fit text boxes and keep the same jokes/beats.
- Save, quit, continue, and language switch all work.

## Risks
- Diorama art consistency across layers. Mitigation: style bible, fixed palette, layered background templates.
- Scope creep into full JRPG systems. Mitigation: prototype scope above is the contract; new ideas go to the concept brief, not the prototype.
- Hosted quota burn. Mitigation: sheets, slicing, local drafts, existing samples first.
