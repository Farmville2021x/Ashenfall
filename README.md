# Ashenfall

Ashenfall is an original dark-fantasy isometric action RPG prototype for Windows, built with Unity.

## Current status

This repository is the project foundation, not a finished MMO or playable Windows build yet. The first milestone is an offline combat prototype with player movement, mouse-directed melee, enemy AI, health, XP/levels, loot pickup, and a basic HUD.

## Project layout

- `Unity/Ashenfall/` — Unity project source and project settings.
- `Launcher/` — Windows launcher source. It checks GitHub Releases, downloads a build ZIP, verifies SHA-256, installs it, and launches `Ashenfall.exe`.
- `.github/workflows/` — automated Windows build/release workflow.

## Build requirements

- Unity 6 (use the exact editor version in `Unity/Ashenfall/ProjectSettings/ProjectVersion.txt`).
- Windows 10/11 for the launcher and player build.
- .NET 8 SDK to build the launcher.

## Releases and launcher

Publish a GitHub Release with a Windows build ZIP containing `Ashenfall.exe` at the archive root and a `SHA256SUMS.txt` file. The checksum file must contain the ZIP's SHA-256 hash followed by two spaces and the exact ZIP filename. The launcher reads the latest release from this repository.

The GitHub Actions workflow is configured to build on a Windows runner. A Unity license secret must be configured in the repository before the Unity build job can run successfully. See `BUILDING.md`.

## Development

The current prototype scripts are under `Unity/Ashenfall/Assets/Ashenfall/Scripts/`. Create a scene and wire the components as described in `Unity/Ashenfall/README.md` before expecting a playable scene.
