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

6. Build the release and open it on GitHub:

   ```bash
   make release V=1.2.0
   ```

   It stops if the tag, version or signature is wrong. Then it builds the zips and opens the `build` folder and GitHub's new release page. The tag, title and notes are filled in; the notes are the version's `CHANGELOG.md` section and the SHA-256 of `Resizer.zip`.

7. Publish it on that page:

   1. Drag `build/Resizer.zip` and `build/Resizer.dSYM.zip` into the attachments box. Keep the names. The app ships without symbols, so the dSYM is the only way to read a crash report from this build.
   2. Leave "Set as the latest release" checked and click **Publish release**.

8. Test the install command from the README on a Mac, or a user account, that has the previous version. Check About Resizer shows the new version.

## Changelog

Add a line under `## Unreleased` in `CHANGELOG.md` for each change people will notice, in the same commit as the change. Skip internal changes.

## Versions

`major.minor.patch`. Bump patch for fixes, minor for new features, major for big changes. Both version keys in `Info.plist` use the same value.
