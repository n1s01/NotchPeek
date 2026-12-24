# NotchPeek

**English** · [Русский](README.ru.md)

Shows beside the notch which apps are open on your neighbouring desktops, and takes you to
any desktop with one click.

![A drop flows out of the notch and switches desktops](docs/showcase.gif)

Free, with no ads and no data collection. It asks for no special permissions. You need a
Mac with Apple Silicon (M1 or later) and macOS 14 or later.

## Installation

Open Terminal, paste the command and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/n1s01/NotchPeek/main/scripts/install.sh | bash
```

![Installing with one command](docs/install.gif)

It downloads the latest version, checks its signature and starts the app. **Run the same
command to update.** See [what's new](CHANGELOG.md).

If you rarely use Terminal, macOS may warn you about pasting. It does so for commands from
any website; you can read what ours does in [install.sh](scripts/install.sh).

> [!WARNING]
> If you download the app with a browser, macOS **blocks** it, and you have to allow every
> new version in System Settings. It has not found a virus: NotchPeek simply doesn't have
> Apple's paid verification, which costs $99 a year. The command above avoids this.

<details>
<summary><b>Without Terminal: download it yourself and allow it to open</b></summary>

<br>

1. Download [NotchPeek.zip](https://github.com/n1s01/NotchPeek/releases/latest/download/NotchPeek.zip),
   unzip it and move NotchPeek to Applications.
2. Open it. When macOS refuses, click “Done”, not “Move to Trash”.
3. Open System Settings → Privacy & Security, scroll down, click “Open Anyway” and confirm
   with your password.

![How to allow a blocked app](docs/blocked.gif)

</details>

## How to use it

### See your neighbouring desktops

The icons left of the notch show where a swipe one way takes you, the icons on the right
show the other way. The nearest one is the next desktop, the smaller and dimmer one is the
desktop after it. They follow your fingers as you swipe.

![Icons beside the notch follow a swipe](docs/swipe.gif)

When there is no room beside the notch, they make way for your menu bar icons and hide.

In full screen they do what your menu bar does. If it hides, so do they, and come back while
you switch desktops or when the pointer touches the top of the screen. You can change that
in the settings.

### Switch desktops

Click the notch, and a drop with all your desktops flows out of it. Click an icon to go
there, or click elsewhere to put the drop away.

You don't even have to click: choose “On hover”, and the drop opens when the pointer rests
on the notch. Just passing by doesn't open it.

![Opening the drop on hover](docs/hover.gif)

## Settings

Click the NotchPeek icon in the menu bar. If you can't see it, open the app again.

| Item | What it does |
| --- | --- |
| Open the drop | On click or on hover |
| Show two steps | A second, farther icon on each side |
| Icons in full screen | Same as the menu bar, always, or only while switching |
| Icon size | Small, normal or large |
| Fit around app menus | Hides the icons on the left when a long menu reaches them. Needs permission to control your whole Mac; everything else works without it |
| Launch at login | Opens NotchPeek together with your Mac |

## Questions

**My desktops change places after switching.** macOS does that by itself. Turn off
“Automatically rearrange Spaces based on most recent use” in System Settings → Desktop &
Dock.

**My screen has no notch.** The icons stand around a dot in the middle of the menu bar.

**It stopped working after a macOS update.** NotchPeek relies on private parts of macOS that
a big update can change. Install the latest version, and if that doesn't help,
[tell us](https://github.com/n1s01/NotchPeek/issues).

**How do I remove it?** Choose “Quit NotchPeek” in its menu and delete the app from
Applications (`~/Applications` if you installed it with the command).

---

Want to build it yourself or help with the code? See [CONTRIBUTING.md](CONTRIBUTING.md).
Licensed under [MIT](LICENSE).
