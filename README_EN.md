# Mao Agents

[中文 README](README.md)

![Mao Agents Demo](docs/assets/readme-demo-en.png)

`Mao Agents` is a small macOS companion that lives above your Dock. It walks along the edge of your desktop and occasionally throws out a powerful line from Mao Zedong's writings when you are tired, discouraged, or drifting.

This fork started from `lil-agents`, but the product direction is now different: less "AI terminal mascot", more "desktop companion + quote reminders + alternate avatar mode".

## Highlights

- Click a character to show a quote, or enable timed auto-quotes
- Import your own quote library instead of using only the built-in set
- Switch each character into an avatar stick-figure mode with your own image
- Keep the original video characters and AI terminal features available, but no longer as the main story
- Themes, sounds, language, and display options all live in the menu bar icon

## How To Switch To Avatar Mode

- By default, the app still launches with the original characters
- Click the menu bar icon and go to `Characters -> Bruce / Jazz -> Mode -> Avatar`
- To use your own face, then go to `Characters -> Bruce / Jazz -> Choose Avatar Image...`
- Quote import, auto-quotes, sounds, themes, and other settings are also under the same menu bar icon

## Install

Download one of these from GitHub Releases:

- `MaoAgents-...-universal-macos.dmg`
- `MaoAgents-...-universal-macos.zip`

Then:

1. Open the `dmg` or unzip the archive
2. Drag the app into `Applications`
3. Launch it

If macOS says the app cannot be opened because it is from an unidentified developer, right-click the app in Finder and choose `Open`. If needed, allow it under `System Settings -> Privacy & Security`.

The current public build is distributed through GitHub Releases and does not yet use Developer ID signing or notarization, so some Macs may require that extra confirmation step.

## Build From Source

1. Open `lil-agents.xcodeproj` in Xcode
2. Select the `LilAgents` scheme
3. Run it

To generate a universal release package:

```bash
bash scripts/release/build_release.sh --arch universal
```

## Privacy

- Quote libraries are stored locally
- Avatar images and crop data stay local
- The app itself does not depend on a cloud account system

If you use the retained AI terminal features, interactions with those providers still follow the rules of the corresponding CLI tools and services.

## Credits And License

This project evolves from `ryanstephen/lil-agents`, with the main changes focused on product framing and interaction goals.

It continues to use the upstream license. See [LICENSE](LICENSE).
