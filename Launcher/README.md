# Ashenfall Launcher

Windows launcher source: `Launcher/AshenfallLauncher/`.

The standalone `AshenfallLauncher.exe` is compiled automatically by the **Ashenfall launcher Windows** GitHub Actions workflow. Download the `AshenfallLauncher-Windows` artifact from a successful workflow run once, extract it, and keep `AshenfallLauncher.exe` anywhere convenient.

Click **Check / Play** in the launcher. It checks the newest GitHub Release for `Ashenfall-Windows-x64.zip` and `SHA256SUMS.txt`, verifies the archive checksum, and installs the game under `%LOCALAPPDATA%\\Ashenfall\\Game`. Future releases are downloaded and installed automatically before launching.

Game releases are produced by the **Godot Windows build** workflow on pushes to `main`. Both the launcher and release builds must succeed for this flow to work.

The launcher updates the *game*, not itself. It currently downloads complete game archives rather than binary deltas, so updates still transfer the latest game in the background. The player does not need to manually download or extract each new version.
