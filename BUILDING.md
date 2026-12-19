# Building and publishing Ashenfall

## Unity license setup
The GitHub Actions workflow uses GameCI on a hosted Windows runner. Add a repository Actions secret named `UNITY_LICENSE` containing the license XML from Unity. The project currently pins Unity 6000.0.35f1. Make sure that editor version is available to the runner and compatible with your Unity license.

## Run the build
Push to `main` to run a validation build. To publish a release, create and push a version tag such as `v0.1.0`. The workflow builds Windows x64, packages the contents so `Ashenfall.exe` is at the ZIP root, generates `SHA256SUMS.txt`, and attaches both files to a GitHub Release.

## Launcher
Build the Windows launcher from `Launcher/AshenfallLauncher` using the command in `Launcher/README.md`. It reads the latest release from this repository.

## Current limitations
The supplied Unity scripts are an offline gameplay foundation, not a finished MMO and not yet a complete configured game scene. Add and test a scene before expecting a playable Windows build. The first GitHub Actions run may fail until the Unity license secret and editor version are correctly configured.
