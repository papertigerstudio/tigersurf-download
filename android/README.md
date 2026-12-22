# Paper Tiger Stud Android
The signed Android APK and latest.json manifest are mirrored from the updated WordPress plugin by the **Mirror signed Android APK** GitHub Actions workflow. The workflow checks every 15 minutes and can be run manually from Actions. GitHub scheduling may be delayed.

Once an Android release has been mirrored:
- [Download Android APK](https://raw.githubusercontent.com/papertigerstudio/tigersurf-download/main/android/PaperTigerStud.apk)
- [Release manifest](https://raw.githubusercontent.com/papertigerstudio/tigersurf-download/main/android/latest.json)

The mirror verifies SHA-256, package, version, and the Paper Tiger Stud signing certificate before publishing. It refuses older versions or a replacement file with the same version code and a different digest. It requires no private signing key or secret on GitHub. Install the latest Forge plugin to make each matching signed APK available for mirroring. The Android app checks the GitHub manifest and offers newer versions; Android must approve the installation. Windows download and update behavior is unchanged.
