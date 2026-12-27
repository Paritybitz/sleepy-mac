# Sleepy Mac

A little MacBook that lives in your menu bar. Click it to keep your Mac awake. No Terminal.

## [⬇ Download for Mac](https://github.com/Paritybitz/sleepy-mac/raw/main/Sleepy-Mac.dmg)

<img src="widget.webp" width="560" alt="Left: the pixel MacBook asleep. Right: the pixel MacBook running with a coffee.">

- **Asleep:** your Mac can sleep as normal.
- **Running with coffee:** your Mac and its screen stay awake, even with the lid closed.

Click to switch. Right-click for Start at Login or Quit.

## Install
1. Open the download and drag **Sleepy Mac** into **Applications**.
2. Open it. Your Mac blocks it the first time: go to **System Settings > Privacy & Security** and click **Open Anyway**.

## Good to know
- Needs macOS 14 or newer.
- It runs the Mac's own `caffeinate -dims` command, and tells macOS to ignore the lid. No password needed. Quit the app and it stops.
- With the lid closed, the screen turns off and the Mac keeps running, on battery too. Do not put it in a bag like that: it can get hot and use up the battery.
- No account, no internet, no data collected.

## Build it yourself
`./build.sh` (needs Xcode)

Not made by or affiliated with Apple.
