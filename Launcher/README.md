# Ashenfall Launcher

Windows Forms launcher targeting .NET 8. It checks the latest GitHub Release for `Farmville2021x/Ashenfall`, downloads the game ZIP, verifies its SHA-256 using `SHA256SUMS.txt`, installs under `%LocalAppData%\Ashenfall\Game`, then starts `Ashenfall.exe`.

## Build on Windows
```powershell
dotnet publish .\AshenfallLauncher\AshenfallLauncher.csproj -c Release -r win-x64 --self-contained true /p:PublishSingleFile=true
```
The executable is in `AshenfallLauncher\bin\Release\net8.0-windows\win-x64\publish\`.

A release must attach exactly one Windows game ZIP and `SHA256SUMS.txt`. The ZIP must contain `Ashenfall.exe` at its root (or one top-level directory below it). The launcher refuses to install a release without a matching checksum.

This is an unsigned early launcher prototype; Windows SmartScreen may warn until a code-signing certificate is used.
