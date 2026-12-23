# Releasing Resizer

The README's install command downloads `Resizer.zip` from the latest GitHub release. Every release needs that file, with that exact name.

## Steps

Replace `1.2.0` with the new version.

1. Start from a clean, up to date `trunk`:

   ```bash
   git checkout trunk && git pull && git status
   ```

2. Set the version in `Resources/Info.plist`:

   ```bash
   make version V=1.2.0
   ```

   In `CHANGELOG.md`, rename `## Unreleased` to `## 1.2.0 - YYYY-MM-DD` with today's date. Add a new empty `## Unreleased` above it.

3. Build from scratch and try it:

   ```bash
   make clean && make run
   ```

   Check About Resizer shows the new version, then resize a few windows.

4. Check the signature:

   ```bash
   make verify
   ```

   `Authority=` should name your code signing certificate. Use the same certificate for every release. If it's missing the build is ad-hoc signed, don't ship that.

5. Commit, tag and push:

   ```bash
   git commit -am "Release 1.2.0" && git tag 1.2.0 && git push origin trunk 1.2.0
   ```

6. Build the zips, `Resizer.zip` with the app and `Resizer.dSYM.zip` with its debug symbols:

   ```bash
   make zip
   ```

7. Copy the release notes, the version's `CHANGELOG.md` section and the zip's SHA-256, to the clipboard:

   ```bash
   make notes V=1.2.0 | pbcopy
   ```

8. Create the release on GitHub:

   1. Open https://github.com/josephscott/resizer/releases/new
   2. Choose a tag: `1.2.0`.
   3. Release title: `Resizer 1.2.0`.
   4. Paste the notes into the description.
   5. Drag `build/Resizer.zip` and `build/Resizer.dSYM.zip` into the attachments box. Keep the names. The app ships without symbols, so the dSYM is the only way to read a crash report from this build.
   6. Leave "Set as the latest release" checked and click **Publish release**.

   To open the folder with the zips in Finder:

   ```bash
   open build
   ```

9. Test the install command from the README on a Mac, or a user account, that has the previous version. Check About Resizer shows the new version.

## Changelog

Add a line under `## Unreleased` in `CHANGELOG.md` for each change people will notice, in the same commit as the change. Skip internal changes.

## Versions

`major.minor.patch`. Bump patch for fixes, minor for new features, major for big changes. Both version keys in `Info.plist` use the same value.
