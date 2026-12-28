# Sleepy Mac

A tiny pixel MacBook in your menu bar. Click it, and your Mac stays awake.

<img src="demo.gif" width="560" alt="A click wakes the pixel MacBook. It keeps running from morning to night. One more click and it naps.">

### [Download for Mac ↓](https://github.com/Paritybitz/sleepy-mac/raw/main/Sleepy-Mac.dmg)

## Why
Your Mac goes to sleep in the middle of long jobs: a download, an export, an AI agent at work. Sleepy Mac stops that with one click, and shows you which mode you are in.

| You see | Your Mac |
|---|---|
| Nap time | Sleeps as normal |
| Wide awake, with coffee | Stays on, and so does the screen |

Click to switch. Right-click for **Start at Login** or **Quit**.

## Install
1. Open the download and drag **Sleepy Mac** into **Applications**.
2. Open it. Your Mac blocks it the first time: go to **System Settings > Privacy & Security** and click **Open Anyway**.

## Good to know
- Needs macOS 14 or newer. Built for Apple silicon and Intel.
- **Keep the lid open for work that matters.** Version 1.2 also tries to stay awake with the lid closed. That part is new and not fully tested.
- Never put a Mac that is awake in a bag. It can get hot and use up the battery.
- No account, no internet, no data collected.

## How it works
It runs `caffeinate -dims`, a command that is already on every Mac. Quit the app and it stops. The creature is drawn in code, one character per pixel: [`App/Pixels.swift`](App/Pixels.swift).

## Build it yourself
`./build.sh` (needs Xcode)

---
<sub>Not made by or affiliated with Apple.</sub>
