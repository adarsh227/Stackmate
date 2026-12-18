# Setting up your MacBook to build Stackmate

This takes about an hour, and most of that is the Xcode download.

## What you need

| Item | Requirement | Cost |
|---|---|---|
| Mac | Apple silicon (M1 or newer) strongly recommended. Intel Macs can't run the latest Xcode. | |
| macOS | The version the latest Xcode requires. Check [Apple's Xcode requirements page](https://developer.apple.com/xcode/system-requirements/) and update macOS first if needed. | Free |
| Free disk space | At least 50 GB (Xcode plus iOS Simulator runtimes) | |
| Apple ID | Any Apple ID, to run the game on your own iPhone | Free |
| Apple Developer Program | Only needed for TestFlight and the App Store | $99/year |
| iPhone | Any iPhone that runs the game's minimum iOS, plus a USB-C or Lightning cable | |

## Step 1: Install Xcode
1. Open the **App Store** on your Mac, search for **Xcode**, and install it. It is a large download (several GB).
2. Open Xcode once. Accept the license and let it install its extra components.
3. When it asks which platforms to download, choose **iOS** (this gets the iPhone Simulator).
4. In Xcode, go to **Settings › Accounts**, click **+**, and sign in with your Apple ID.

Check it worked. Open **Terminal** and run:
```bash
xcodebuild -version
xcrun simctl list runtimes | grep iOS
```

## Step 2: Install Homebrew and the command line tools
Homebrew is a package manager for Mac developer tools. Install it from [brew.sh](https://brew.sh) by pasting the one-line command shown there into Terminal. Then install:
```bash
brew install git xcodegen gh
```
- **git** tracks the code.
- **xcodegen** generates the Xcode project from `project.yml`.
- **gh** is the GitHub command line tool. Run `gh auth login` once to sign in.

## Step 3: Get the code
```bash
mkdir -p ~/Developer && cd ~/Developer
gh repo clone adarsh227/stackmate
cd stackmate
```

## Step 4: Generate the project and run it
```bash
xcodegen
open Stackmate.xcodeproj
```
In Xcode:
1. Pick the **Stackmate** scheme and an **iPhone** simulator at the top of the window.
2. Press **⌘R** to build and run. You'll see a home screen and a demo board where you can tap a piece and move it.
3. To run the rules tests, switch the scheme to **GameCore** and press **⌘U**. Or in Terminal: `cd Packages/GameCore && swift test`.
4. In the Stackmate target's **Signing & Capabilities** tab, choose your Apple ID's team under **Team**. If Xcode complains about the bundle ID, change `com.yourname` in `project.yml` to something unique to you, then run `xcodegen` again.

## Step 5: Run it on your iPhone
1. Connect the iPhone to the Mac with a cable and tap **Trust** on the phone.
2. On the iPhone, turn on **Settings › Privacy & Security › Developer Mode** and restart when asked.
3. In Xcode, pick your iPhone at the top of the window and press **⌘R**.
4. The first time, the iPhone may block the app. Go to **Settings › General › VPN & Device Management**, tap your Apple ID, and tap **Trust**.

With a free Apple ID, the app stops opening after 7 days. Press ⌘R again to reinstall it. A paid developer account removes this limit and unlocks TestFlight.

## Step 6 (later): Prepare for the App Store
1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/).
2. Apply for the [App Store Small Business Program](https://developer.apple.com/app-store/small-business-program/), so Apple's fee is 15% instead of 30%.
3. In [App Store Connect](https://appstoreconnect.apple.com), create the app and the non-consumable in-app purchase `fullgame`.

## Optional tools
- **SF Symbols** app (free from Apple) for UI icons.
- **Claude Code** in Terminal, so Claude can build and run tests on your Mac directly.
