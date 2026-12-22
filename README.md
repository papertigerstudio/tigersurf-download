# Paper Tiger Stud for Windows and Android

Windows: [TigerSurf-portable.exe](https://github.com/papertigerstudio/tigersurf-download/raw/main/TigerSurf-portable.exe) (portable, no install).

Windows launcher 1.10.150 checks the published game manifest at startup, before Play, periodically during play, and on F5. It verifies every downloaded game's file length and SHA-256, stages the complete release before activation, rejects older releases, and retains the last verified game and existing saves. The bundled game runs without a connection. The website must be updated to a newer game version before it can supply newer assets.

The Windows wrapper is unsigned, so Windows may display a security warning. Verify the download against [the published version and SHA-256](windows/latest.json).

## Android

[Android release and update instructions](android/README.md). Signed APK releases are published and verified through GitHub. Download only from this repository or the official website download button.
