Read docs/00_PROCES_I_UGOVORI.md, then your own plan (A or B). Only change files in your own zone.
Developer A (core, branch feat/core): docs/01_CORE_PROPOSAL.md is the working plan and roadmap; it overrides
docs/PLAN_A_JEZGRO_IGRE.md where they differ. Work one milestone at a time and mark it done in that file.
Contracts (EventBus, LevelAPI, Skins API, level format) do not change without agreement of both developers.

Agreed changes to the original plans (decided 2026-12-04, see README "Design decisions"):
- One large scrolling Jungle level with a following camera, not three fully visible 12x12 rooms.
- Room rotation turns square "rotation chambers" inside the level, not the whole world.
- Clean Godot 4.7.2 project with Plan A's architecture (pure simulation in scripts/sim/).

Engineering rules:
- GDScript with static typing everywhere practical.
- scripts/sim/ never touches nodes or signals; it returns events. Only level_controller.gd emits EventBus signals.
- The renderer draws from SimState every frame; events are only for one-off effects.
- Run the tests before every commit: godot --headless -s tests/run_tests.gd
- Conventional Commits (feat:, fix:, refactor:, chore:, test:, docs:).
