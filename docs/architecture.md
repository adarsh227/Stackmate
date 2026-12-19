# Stackmate: technical architecture

Version 0.1 (draft), December 2026.

## 1. Principles
1. **Native and offline.** Swift only, Apple frameworks only, with no third-party SDKs and no network code of our own.
2. **Rules are pure code.** All game rules live in a separate Swift package, `GameCore`, with no UIKit, SwiftUI or SpriteKit imports. That makes the rules fast to unit test, possible to run from the command line, and reusable if we port to another platform later.
3. **One-way data flow.** The game state is a plain value. The player's input becomes an `Action`. The rules engine turns `(state, action)` into a new state plus a list of `Event`s (moved, captured, shattered, and so on). The UI only renders the state and plays the events as animations.
4. **Deterministic.** Every random choice comes from a seeded generator stored in the run. The same seed and the same moves always produce the same game, which makes bugs reproducible and daily challenges possible.

## 2. Tech stack

| Concern | Choice | Why |
|---|---|---|
| Language | Swift 6 (strict concurrency) | Apple's current language. Catches threading bugs at compile time. |
| App shell, menus, build phase, paywall | SwiftUI | Fast to build standard screens. Accessibility and Dynamic Type for free. |
| Board rendering and animation | SpriteKit, embedded with `SpriteView` | Built into iOS, made for 2D games, with physics for brick scatter. No engine license. |
| Game rules and AI | `GameCore` Swift package | Pure Swift, unit tested |
| Save data | `Codable` structs written as JSON to Application Support | Simple, versioned, easy to inspect. No database needed. |
| Settings | `UserDefaults` via `@AppStorage` | Standard for small preferences |
| Purchase | StoreKit 2 | Purchases are verified on the device, so no server is needed |
| Sound | AVFoundation (`AVAudioEngine`) | Low-latency sound effects |
| Haptics | Core Haptics, with `UIImpactFeedbackGenerator` as fallback | Custom patterns for captures |
| Tests | Swift Testing (`@Test`) for GameCore, XCTest UI tests for key flows | Swift Testing is Xcode's current test framework |
| Project file | XcodeGen (`project.yml`) | The Xcode project is generated from a short text file, so it merges cleanly in git |

Why not Unity or Godot: you asked for native. SpriteKit covers what a 2D board game needs, keeps the app small, starts fast, and has no engine fees or extra runtime.

## 3. Module diagram

```mermaid
flowchart TB
  subgraph App["Stackmate app target (iOS)"]
    UI["SwiftUI screens<br/>Home, Build, Paywall, Settings, Summary"]
    Scene["BoardScene (SpriteKit)<br/>renders board, plays events"]
    Session["GameSession (@Observable)<br/>owns current state, sends actions"]
    Store["EntitlementStore<br/>StoreKit 2"]
    Persist["SaveStore<br/>JSON files"]
    FX["Feedback<br/>audio + haptics"]
  end
  subgraph Core["GameCore Swift package (no UI imports)"]
    Model["Model<br/>Board, Piece, Brick, RunState"]
    Rules["Rules engine<br/>move generation, apply(action)"]
    AI["AI<br/>alpha-beta search + scoring"]
    Gen["Generator<br/>seeded boards and rewards"]
  end
  UI --> Session
  Scene --> Session
  Session --> Rules
  Session --> AI
  Session --> Gen
  Session --> Persist
  Session --> FX
  UI --> Store
  Rules --> Model
  AI --> Rules
  Gen --> Model
```

## 4. A turn, step by step

```mermaid
sequenceDiagram
  participant P as Player
  participant S as BoardScene
  participant G as GameSession
  participant R as Rules (GameCore)
  participant A as AI (GameCore)
  P->>S: tap Rook, tap target square
  S->>G: send(.move(from, to))
  G->>R: apply(state, action)
  R-->>G: newState + [moved, captured, shattered]
  G->>S: play events (animations)
  G->>G: autosave
  P->>S: tap End turn
  G->>A: bestMove(newState) on a background task
  A-->>G: action
  G->>R: apply(state, aiAction)
  R-->>G: state + events + next intent preview
  G->>S: play events, show intent
```

## 5. Key types in GameCore (sketch)

```swift
public enum BaseKind: String, Codable, Sendable { case king, queen, rook, bishop, knight, pawn }
public enum BrickKind: String, Codable, Sendable { case shield, laser, armor, jetpack, magnet, bomb, anchor, plate }
public enum Side: String, Codable, Sendable { case player, enemy }
public enum Terrain: String, Codable, Sendable { case floor, wall, gap }

public struct Square: Hashable, Codable, Sendable { public var row: Int; public var col: Int }

public struct Piece: Identifiable, Codable, Sendable {
    public let id: UUID
    public var side: Side
    public var base: BaseKind
    public var stack: [BrickKind]   // index 0 = top brick, max 5
}

public struct BoardState: Codable, Sendable {
    public var terrain: [[Terrain]]          // 8 x 8
    public var pieces: [Square: Piece]
    public var looseBricks: [Square: [BrickKind]]
    public var turn: Side
}

public enum Action: Codable, Sendable { case move(Piece.ID, to: Square), endTurn, undo }
public enum Event: Sendable { case moved(Piece.ID, Square, Square), captured(Piece.ID, at: Square),
                              shattered([BrickKind], at: Square), pickedUp(Piece.ID, [BrickKind]), pushed(Piece.ID, to: Square) }

public struct RunState: Codable, Sendable {
    public var schemaVersion: Int
    public var seed: UInt64
    public var boardIndex: Int               // 0...7
    public var board: BoardState
    public var squad: [Piece]
    public var salvage: Int
    public var rngState: UInt64
}

public protocol Rules { func legalMoves(for piece: Piece.ID, in state: BoardState) -> [Square]
                        func apply(_ action: Action, to state: BoardState) throws -> (BoardState, [Event]) }
```

Brick effects are implemented as small rule hooks (`beforeMove`, `onCapture`, `onCaptured`), so adding the next 32 bricks doesn't mean changing the core move logic.

## 6. Repository layout

```
stackmate/
├── README.md
├── project.yml                  XcodeGen spec; run `xcodegen` to make Stackmate.xcodeproj
├── App/
│   ├── Sources/
│   │   ├── StackmateApp.swift   app entry point
│   │   ├── Screens/             SwiftUI: Home, Build, Paywall, Settings, Summary
│   │   ├── Board/               SpriteKit BoardScene and node types
│   │   ├── Session/             GameSession (state owner)
│   │   ├── Services/            EntitlementStore, Feedback
│   │   └── Resources/           Assets.xcassets, sounds, Localizable.xcstrings
│   ├── Tests/                   app unit tests (session, save migration)
│   └── UITests/                 smoke tests: launch, play a move, paywall shows
├── Packages/
│   └── GameCore/
│       ├── Package.swift
│       ├── Sources/GameCore/    Model, Rules, AI, Generator, RunState
│       ├── Sources/GameSave/    SaveStore, Profile (uses Foundation, no UI)
│       ├── Sources/balance/     self-play report for tuning difficulty
│       └── Tests/               GameCoreTests, GameSaveTests
├── Config/
│   └── Stackmate.storekit       local StoreKit test config (fake purchases in Simulator)
└── docs/
    ├── functional-spec.md
    ├── architecture.md          this file
    ├── setup-macbook.md
    └── wireframes/
```

## 7. Purchases (StoreKit 2, no server)
- `EntitlementStore` loads the product, listens to `Transaction.updates` at launch, and checks `Transaction.currentEntitlements` for the full game ID.
- StoreKit 2 transactions are signed by Apple and verified on the device (`VerificationResult.verified`), so no receipt server is needed.
- The verified result is cached in the Keychain, so the full game stays unlocked offline. It is checked again whenever the App Store is reachable, and refunds remove it.
- `Config/Stackmate.storekit` lets you test buying, refunding and restoring in the Simulator without a real account.

## 8. Saving
- `SaveStore` lives in its own `GameSave` target in the GameCore package, so `swift test` covers it. It writes `run.json` and `profile.json` (unlocks, best scores) to Application Support with atomic writes after each turn.
- Each file carries `schemaVersion`. On load, older versions run through migration functions, which are covered by tests that use saved sample files.

## 9. Performance budgets
- 60 fps board animation on iPhone 12 and newer.
- AI move under 300 ms (search runs on a background task and never blocks the UI). The search is capped by positions scored, not by time, so the same board always gets the same move.
- After changing the AI or the difficulty table, run `swift run -c release balance` in `Packages/GameCore` to see win rates and move times per board.
- Cold launch to the home screen under 1.5 s.
- App download size under 60 MB.

## 10. Testing and CI
- GameCore: unit tests for every base's moves, every brick effect, capture and salvage, win and loss, and generator determinism (same seed, same board). Run with `swift test` or in Xcode (⌘U).
- App: tests for saving and migrations, plus 2 or 3 UI smoke tests.
- CI (optional, later): a GitHub Actions workflow on a macOS runner that runs `xcodegen` and `xcodebuild test`. macOS minutes on private repos count at 10× in GitHub's free allowance, so run it on pull requests only.

## 11. Release path
1. Run on your own iPhone from Xcode. This works with a free Apple ID, but the app expires after 7 days.
2. Join the Apple Developer Program ($99/year) and enroll in the Small Business Program.
3. Archive in Xcode, upload to App Store Connect, test with TestFlight.
4. Set up the in-app purchase, privacy label ("Data Not Collected"), screenshots, then submit for review.

## 12. Porting later
GameCore has no Apple UI dependencies. For Android, the options are: compile it with Swift for Android, or port the rules to Kotlin using the GameCore tests as the spec. The SwiftUI and SpriteKit layers would be rewritten either way.
