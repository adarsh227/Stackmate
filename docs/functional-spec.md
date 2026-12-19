# Stackmate: functional specification

Version 0.1 (draft), December 2026. Working title "Stackmate" is a placeholder until a name and trademark check are done.

## 1. Summary

Stackmate is a single-player, turn-based strategy game for iPhone. It plays on a chess-like 8×8 board, but every piece is built from snap-on bricks. A piece's **base** decides how it moves, and the **bricks** stacked on it decide what it can do. Captured pieces shatter into loose bricks that either side can pick up. A run is a series of boards against an on-device AI, with a build phase between boards where you upgrade your squad.

The game runs fully offline. It has no server, no account, no ads and no tracking.

## 2. Goals and non-goals

**Goals for version 1.0**
- A run takes 20 to 40 minutes and can be paused at any time.
- Players can read the board at a glance: taller pieces are stronger.
- Every action feels physical, with a snap sound and haptic pulse.
- Fully playable offline, from first launch onward.
- Monetization: free download, with one in-app purchase that unlocks the full game (see section 9).

**Non-goals for 1.0**
- Multiplayer, online leaderboards, cloud save, accounts.
- iPad-specific layout (the iPhone layout runs on iPad), Android, Mac.
- Ads, subscriptions, consumable purchases, loot boxes.

## 3. Platform

| Item | Decision |
|---|---|
| Device | iPhone, portrait only |
| Minimum iOS | iOS 18 (to be confirmed against the latest Xcode's supported range) |
| Language | English at launch, with all strings in a String Catalog so translation is easy later |
| Network | None required. The only network use is Apple's own StoreKit purchase flow. |

## 4. Core concepts

### 4.1 Board
- An 8×8 grid on a studded baseplate.
- Terrain per square: **floor** (normal), **wall** (blocks movement and line of sight, can be jumped by Jetpack), **gap** (cannot be entered unless bridged by a Plate brick).
- Squares can hold one piece, and any number of loose bricks.

### 4.2 Pieces
A piece = one **base** + a **stack** of 0 to 5 bricks (top of stack listed first).

| Base | Movement (same as chess) | Notes |
|---|---|---|
| King | 1 square any direction | The player's commander. If it is captured, the run ends. The enemy boss is also a King. |
| Queen | Any distance, straight or diagonal | |
| Rook | Any distance, straight | |
| Bishop | Any distance, diagonal | |
| Knight | L-shape jump | Ignores walls by default |
| Pawn | 1 forward, captures diagonally | Promotion is replaced by bricks; pawns don't promote |

### 4.3 Bricks (starter set for 1.0)
Each brick is a modifier. Effects stack in order from the bottom of the stack up.

| Brick | Effect |
|---|---|
| Shield | When this piece captures, it pushes the target back 1 square instead. If the target can't move back, it is captured. |
| Laser | When this piece captures, it also hits the next square in the same line. |
| Armor | When this piece would be captured, it loses this brick instead and stays put. |
| Jetpack | Can jump over one piece or wall once per move. |
| Magnet | Before moving, pull the top brick off one adjacent enemy and attach it here. |
| Bomb | When this piece is captured, it also damages all adjacent enemy pieces (each loses its top brick). |
| Anchor | Cannot be pushed or pulled. |
| Plate | Can be dropped on a gap square to turn it into floor (uses up the brick). |

The full game targets 40 bricks. The other 32 are designed after the prototype is fun.

### 4.4 Capture, shatter and salvage
1. When a piece is captured, it is removed and its bricks shatter as **loose bricks** onto the empty floor squares around it (one brick per square, wrapping around if there are more bricks than squares). A Bomb brick is used up in the explosion and doesn't drop.
2. A piece that ends its move on a square with loose bricks snaps them onto its stack, top first, until it reaches 5 bricks.
3. Enemies can pick up loose bricks too. Because bricks scatter, the capturing piece doesn't get them for free: someone has to move onto them.
4. Visual: capture plays a shatter animation, with bricks scattering and settling.

### 4.5 Turns
- The player and the AI alternate turns. Each side moves one piece per turn.
- **Intent preview:** at the start of the player's turn, and again after their move, the game shows which of their pieces the AI could hit next turn (dashed red). This gives the "Into the Breach" style of planning ahead. Settings has three levels: **Full preview** also names the move the AI is planning, **Threats only** (the default) doesn't, and **Off** shows nothing.
- **Undo:** the player may undo their last move once per turn, until they press End turn.

### 4.6 Winning and losing a board
- **Win** by capturing the enemy boss (King), or by capturing all other enemy pieces.
- **Lose the run** if your King is captured.
- Pieces you lose stay lost for the rest of the run.

## 5. Run structure

1. **New run:** the player starts with King, Pawn, Knight, Rook and Queen, each with 0 to 1 random bricks. Every run has a random seed.
2. **Board 1 to 8:** procedurally generated from the seed. Difficulty rises with more enemies, taller enemy stacks and more terrain. Boards 4 and 8 have a boss with special bricks.
3. **Build phase** after each cleared board:
   - Choose 1 of 3 reward bricks and drag it onto a piece.
   - Spend salvage (earned from captures) to reroll the 3 rewards.
   - Optionally **break apart** a piece's stack to move bricks between pieces.
4. **Run end:** after board 8 (victory) or when the King falls. Shows a summary, a score and any newly unlocked bricks.

### 5.1 Meta-progression (offline)
- Bricks unlock permanently as you reach milestones (for example, "capture 50 pieces with a Laser piece"). Unlocked bricks enter the reward pool.
- Best score and best board reached are stored locally.

## 6. AI opponent
- Runs on the phone, with no network.
- 1.0 uses a scored search (minimax with alpha-beta pruning): 1 move deep on boards 1 to 4, 2 on boards 5 and 6, and 3 on boards 7 and 8. Its scoring considers piece value and bricks, pieces left open to capture, closing in on the player's King, loose bricks within reach, and the safety of its own King.
- Each board sets how deep the enemy looks, how hard it attacks, and how well it notices open pieces. Difficulty comes from that and the board setup, never from hidden information or cheating.
- Turn time must stay under 300 ms on an iPhone 12 or newer.

## 7. Screens

Wireframes are grayscale layouts. The [color mockup](https://claude.ai/artifact/QeuhNVWtksfF877M2zJnpm) shows the intended look. Numbered markers on each wireframe match the numbered requirements under it.

### 7.1 Home
![Home wireframe](wireframes/01-home.svg)

1. **Continue run** shows the current board number. It only appears when a saved run exists.
2. **New run** starts a fresh run. If a run is in progress, it first asks "Abandon current run?"
3. **Brick collection** shows all bricks, with locked ones as silhouettes and their unlock hint.
4. **Settings:** enemy preview, sound, music, haptics, reduce motion, restore purchase, credits, privacy.

### 7.2 Battle
![Battle wireframe](wireframes/02-battle.svg)

1. Menu: resume, restart board (costs nothing, but the run's score is marked "restarted"), settings, quit to home (the run is saved).
2. Intent banner: says how many pieces are in danger, which matches the dashed squares, or names the AI's planned move with Full preview. Hidden when the preview is off.
3. Board:
   - Tap a piece to select it and show valid moves (dots) and captures (red outline).
   - Tap a dot to move, or drag the piece.
   - Tap an enemy piece to see its bricks and its threatened squares.
   - Long press any piece to show its info panel.
4. Info panel for the selected piece: base, height, and each brick with a one-line effect.
5. **End turn** hands the turn to the AI. **Undo** reverts this turn's move.

Feedback: a snap sound and light haptic on every move, a heavier haptic on capture, slow motion on boss capture.

### 7.3 Build phase
![Build phase wireframe](wireframes/03-build.svg)

1. Reward tray with 3 bricks. Select one, then drag it onto a piece (or tap a piece to attach). A dashed slot shows where it will snap.
2. Squad view shows each surviving piece at its real stack height. Tap a piece to see its bricks, and drag a brick off to remove it (it goes to a holding tray for this phase).
3. **Break apart** returns all of a piece's bricks to the tray to rearrange. **Next board** is disabled while bricks are still in the holding tray, or asks before discarding them.

### 7.4 Unlock full game (paywall)
![Paywall wireframe](wireframes/04-paywall.svg)

Shown when a free player clears board 3 of a run, and from Settings.

1. A list of exactly what the unlock adds.
2. The buy button shows the localized price from the App Store, never hard-coded.
3. **Not now** ends the free run with a normal run summary. It never blocks the player or nags again in the same session.
4. **Restore purchase** is always visible (Apple requires it).

### 7.5 Run summary
![Run summary wireframe](wireframes/05-run-over.svg)

1. Stats: boards cleared, captures, tallest stack and score, with the best score next to it.
2. Bricks unlocked during this run.

## 8. Saving
- The game saves automatically after every turn and every build-phase change. Killing the app never loses more than one move.
- One run in progress at a time.
- Saves are stored on the device only. iCloud sync can come later.
- Save files carry a version number, so updates can migrate old saves.

## 9. Monetization: free download with a one-time full game unlock

| | Free | Full game (one purchase) |
|---|---|---|
| Boards per run | First 3 | All 8, with bosses on boards 4 and 8 |
| Brick pool | 8 starter bricks | All 40 |
| Daily challenge | No | Yes (seeded from the date, works offline) |
| Endless mode | No | Yes |
| Ads | Never | Never |

- One **non-consumable** in-app purchase: `com.<yourcompany>.stackmate.fullgame`. Price to be decided, likely $3.99 to $6.99.
- Family Sharing on.
- The unlock works offline after purchase (cached on the device, and confirmed again whenever the App Store is reachable).
- App Store listing says clearly: "Free to try. One purchase unlocks the full game. No ads."
- Enroll in Apple's Small Business Program so Apple's fee is 15% instead of 30%.

## 10. Audio, haptics and motion
- Sounds: snap (move), clack (attach brick), shatter (capture), boss shatter, UI taps, plus one music loop per area.
- Haptics: light on move, medium on attach, heavy on capture, a pattern for boss capture. They can be turned off.
- Reduce Motion (iOS setting or in-game): no slow motion or screen shake, and simple fades replace scatter animations.

## 11. Accessibility
- Every piece shows a chess-piece picture of its base, so color is never the only signal.
- VoiceOver labels for each square, for example "Rook, yours, 3 bricks: Shield, Laser, Armor, row 7 column D".
- Dynamic Type in menus and info panels.
- Touch targets at least 44 points.

## 12. Privacy
- No data leaves the device. No analytics, no tracking, no third-party SDKs.
- App Store privacy label: "Data Not Collected."

## 13. Acceptance criteria for the first playable build (plan step 2)
- [ ] One board plays from start to win or loss against the AI on an iPhone.
- [ ] All 6 bases move correctly. Unit tests cover every base.
- [ ] Shield, Laser, Armor and Jetpack work, with tests.
- [ ] Capture shatters bricks onto nearby squares, and moving there picks them up.
- [ ] Intent preview matches the AI's actual next move in at least 90% of turns (the AI may change its mind if the player's move changes the board).
- [ ] The app works in Airplane Mode.

## 14. Open questions
1. Final name (needs an App Store and trademark search).
2. Price of the unlock.
3. Is the King too fragile as a "lose the run" piece? The prototype will tell.
4. Should the free tier be "first 3 boards" or "the first 2 runs in full"?
