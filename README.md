# Lost Fragment

**A 2D puzzle adventure about an explorer, an old temple and the memories it keeps.**

Cut through vines, push boulders, dodge falling rocks and enemies, and collect the memory fragments that open
each room's gate. Somewhere in every room a chest hides the key diamond. Along the way you meet an older version
of yourself, frozen in the ice, and at the very end you decide which of you remains.

Lost Fragment is inspired by the classic mobile game Diamond Rush (2006) and made with Godot 4 by a team of
two developers and two designers during a 48-hour hackathon.

## Features

- **Three hand-crafted rooms**, each a large level to explore:
  - **Jungle**: vines and bushes, snakes, a trapped snake that becomes your friend, and a temple that floods
    behind you.
  - **Ice**: thin ice that breaks under your feet, falling icicles, ice bats and a floor that collapses as you
    run.
  - **Memory**: a dark tomb lit only by your head lamp, with cacti, scorpions, sun plates that open stone doors
    and walls of spikes closing in.
- **Physics puzzles**: boulders and diamonds fall and roll. Push a boulder onto a snake, bat or scorpion to
  crush it, but never stand under one.
- **Rotation chambers** that turn part of the level by 90°, so everything heavy falls a new way.
- **Three hearts per room**, checkpoints and undo. Find a heart chest with full hearts and you get a
  shield that can even stop a falling boulder.
- **A story told through film**: an intro, messages carved on stone tablets and an ending with a choice.
- **Hero skins** in the shop, bought with a real payment flow (Payten test environment).
- English and Serbian, keyboard and gamepad, fullscreen or windowed.

## Controls

| Action       | Keyboard      | Gamepad |
| ------------ | ------------- | ------- |
| Move         | Arrows / WASD | D-pad   |
| Undo         | Z             | X       |
| Restart room | R             | Y       |
| Pause        | Esc           | Start   |
| Confirm      | Enter / Space | A       |
| Fullscreen   | F11           |         |

## Running the game

1. Install [Godot 4.7.2](https://godotengine.org/download) (Standard build, not .NET).
2. Open `project.godot` in Godot and press **F5**. The game starts fullscreen on the intro and the main menu.

The shop needs the payment server (below). Without it the shop shows as offline, and the rest of the game works
as normal.

## Shop and payments

Skins are bought on Payten's own payment page in the browser, so the game never sees card details. A small Node
server keeps the prices, creates the order, and checks with Payten that the payment really went through before
it unlocks the skin.

```sh
cd backend
npm install
cp .env.example .env     # fill in the Payten test credentials
npm start                # http://localhost:3000
```

Buying needs an account (LOG IN in the main menu). More about the server: [backend/README.md](backend/README.md).

## For developers

- Tests: `godot --headless -s tests/run_tests.gd` (exit code 0 means everything passed), and `npm test` in
  `backend/` for the payment server.
- How the game is built (rules, architecture, level format, payments) is described in
  [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md).

## Built with

[Godot 4](https://godotengine.org) (GDScript), Node.js and Express, and the
[Payten](https://www.payten.com) payment gateway.
