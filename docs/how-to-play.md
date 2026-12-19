# How to play Stackmate

The app has the same guide: tap **How to play** on the home screen, or in the menu during a board. When a rule changes, update this page and `App/Sources/Screens/HelpView.swift` together.

## The basics
1. **Take the enemy King.** Or capture every other enemy piece. If your own King is taken, the run is over.
2. **Move one piece, then End turn.** Tap a piece to see where it can go, then tap a square. Yellow dots are free squares and red outlines are captures. Undo takes the move back until you press End turn.
3. **Watch the red warnings.** A dashed red square means the enemy can hit that piece of yours. The squares update after your move, so check them before you press End turn. Letters and numbers on the edge name each square, like F2.
4. **Collect the bricks.** A captured piece shatters, and its bricks land around it. End a move on loose bricks to snap them on, up to 5 per piece. The enemy can take them too.

## How pieces move
The picture on each piece shows what it is, and it moves as in chess.

| Piece | Moves |
|---|---|
| King | One square in any direction |
| Queen | Any distance in any direction |
| Rook | Any distance in a straight line |
| Bishop | Any distance diagonally |
| Knight | An L-shaped jump, over anything in the way |
| Pawn | One square forward; captures diagonally forward |

Black squares are gaps and pale squares are walls. Pieces can't stop on either one, and only Knights and Jetpacks can jump over them.

## What bricks do
| Brick | Color | Effect |
|---|---|---|
| Shield | Blue | Pushes the target back 1 instead of capturing |
| Laser | Red | Also hits the square behind the target |
| Armor | Gray | Loses this brick instead of being captured |
| Jetpack | Yellow | Can hop over one piece, wall or gap |
| Magnet | Purple | Pulls a brick off an adjacent enemy before moving |
| Bomb | Green | When captured, knocks a brick off nearby enemies |
| Anchor | Brown | Can't be pushed or pulled |

A piece holds up to 5 bricks, and all of them work at once. A Jetpack does nothing for a King or a Knight, so put it on another piece.

## Between boards
A run is 8 boards, each harder than the last. Boards 4 and 8 have a boss King with extra bricks. After each win you can:
- Pick 1 of 3 reward bricks and snap it onto a piece.
- Spend 2 salvage to swap the 3 rewards. Each capture earns 1 salvage.
- Take bricks off one piece and put them on another.

## Questions
**Is there check or checkmate?**
No. Nothing stops you leaving your King in danger, and the enemy will take it. Look for a dashed red square around your King before you press End turn.

**Can I see what the enemy will do next?**
Yes. Open Settings and set Enemy preview to Full preview, and the line above the board names the move it's planning. It can still change its mind after you move. Threats only marks the pieces it can hit, and Off hides all warnings.

**Why didn't my capture work?**
The target probably had Armor, which breaks instead of the piece. Or your piece has Shield, which pushes the target back instead of taking it. Either way, your piece stays where it was. Attack again to finish the job.

**How do I take a King with a Shield piece?**
Pin it first. Shield only captures when the target has nowhere to go: the edge of the board, a wall, a gap or another piece behind it. Adding a Laser also works, because it hits the piece you just pushed.

**Does the order of bricks matter?**
Only for what you lose first. Magnets and Bombs knock off the top brick. Every brick works wherever it sits in the stack.

**Do lost pieces come back?**
Not during a run. Pieces that survive a board keep their bricks for the next one, so protecting them matters.

**What if I get stuck on a board?**
Open the menu and choose Restart board. It's free, but your run summary will show it. You can't restart after your King falls.

**Can I close the app in the middle of a run?**
Yes. The game saves after every move. Tap Continue run on the home screen to carry on. Deleting the app erases your run and your best score.

**How is my score worked out?**
300 for each board cleared, 20 for each capture, 50 for each brick in your tallest stack, and 1,000 for clearing all 8 boards.

**How much of the game is free?**
The first 3 boards of every run. The full game carries on to board 8. It isn't on sale yet.

**Do I need the internet?**
No. Everything runs on your phone, with no account.
