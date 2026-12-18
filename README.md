# Stackmate (working title)

An offline, turn-based strategy game for iPhone. You play on an 8×8 chess-like board, but every piece is built from snap-on bricks: the base decides how a piece moves, and the bricks stacked on it decide what it can do. Captured pieces shatter into loose bricks that either side can grab.

- No server, no account, no ads, no tracking.
- Free to try, with one purchase that unlocks the full game.

## Docs
- [Functional spec](docs/functional-spec.md), with wireframes
- [Technical architecture](docs/architecture.md)
- [MacBook setup guide](docs/setup-macbook.md)
- [Color mockup](https://claude.ai/artifact/QeuhNVWtksfF877M2zJnpm) (private to the owner)

## Quick start (on a Mac with Xcode)
```bash
brew install xcodegen
xcodegen
open Stackmate.xcodeproj
```
Then press ⌘R. Rules tests: `cd Packages/GameCore && swift test`.

## Layout
| Path | What's there |
|---|---|
| `App/` | The iPhone app: SwiftUI screens, board rendering, game session |
| `Packages/GameCore/` | Game rules, AI and board generator in pure Swift, with tests |
| `Config/` | StoreKit test configuration (to come) |
| `docs/` | Spec, architecture, setup guide, wireframes |
| `project.yml` | XcodeGen spec that generates the Xcode project |

## Status
Step 2 of 4: one playable board (Crossfire) against an on-device AI, with Shield, Laser, Armor, Jetpack, Magnet, Bomb and Anchor bricks, shatter and salvage, enemy intent preview, Undo and haptics. Runs, the build phase, saving and the purchase come next.
