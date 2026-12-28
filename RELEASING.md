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

   Check About Resizer shows the new version, then resize a few windows. `make check-windows` tries the common cases on test windows. The first time, it needs Accessibility access for "Resizer Window Checks".

4. Check the signature:

   ```bash
   make verify
   ```

   It should say `Authority=Resizer Signing`, see [Signing certificate](#signing-certificate).

5. Commit, tag and push:

   ```bash
   git commit -am "Release 1.2.0" && git tag 1.2.0 && git push origin trunk 1.2.0
   ```

6. Publish the release:

   ```bash
   make release V=1.2.0
   ```

   Leave the mouse and keyboard alone while it checks real windows, about 20 seconds. It stops if the tag, version or signature is wrong, or a test fails. Then it builds `Resizer.zip` with the app and `Resizer.dSYM.zip` with its debug symbols, and pushes them to a temporary branch. The Release workflow on GitHub publishes them and deletes the branch. The notes are the version's `CHANGELOG.md` section and the SHA-256 of `Resizer.zip`. At the end it checks that the public download is the file built here.

   To look the release over before it is public, use `make release V=1.2.0 DRAFT=1`. Then publish the draft on GitHub.

   If it says GitHub has not finished, look at the [Release workflow](https://github.com/josephscott/resizer/actions/workflows/release.yml). It is safe to run `make release` again.

7. Test the install command from the README on a Mac, or a user account, that has the previous version. Check About Resizer shows the new version.

The app ships without symbols, so `Resizer.dSYM.zip` is the only way to read a crash report from that build.

## Signing certificate

Releases are signed with a self-signed certificate named `Resizer Signing`. macOS ties people's Accessibility permission to that exact certificate, so use the same one for every release. With any other, even a new one with the same name, everyone has to grant access again.

- It expires on 2046-12-18. Its SHA-1 is `fd75940489369282540b37246cfcca540cd01e6b`, and `make release` checks for it.
- Keep a backup of the certificate and its private key, as a password-protected `.p12` file outside this repository. Anyone who has the key can sign an app that macOS treats as Resizer.
- `codesign` can't sign with an expired certificate. Installed copies keep working after it expires.
- 1.1.0 and 2.0.0 were signed with an earlier certificate, `Joseph Scott`.

## Changelog

Add a line under `## Unreleased` in `CHANGELOG.md` for each change people will notice, in the same commit as the change. Skip internal changes.

## Versions

`major.minor.patch`. Bump patch for fixes, minor for new features, major for big changes. Both version keys in `Info.plist` use the same value.
