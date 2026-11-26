# Maintaining releases

The public project contains the generic formatter only. Runtime data and older private deployment scripts do not belong in this repository.

## Local release

1. Update `version.txt`, the version in `src/YouTubeTitleFixer.ahk`, and the version checks in `src/UpdateCore.ahk` together.
2. Update CHANGELOG, NOTICE, and download filenames in documentation.
3. Run `py scripts/build.py`. For input-related changes, also run `py scripts/build.py --desktop-tests` on an idle interactive desktop.
4. Inspect the final ZIP and its checksum. The package includes the full application/build source and pinned runtime source.
5. Commit and tag the reviewed code, then upload `dist/*.zip` and `dist/SHA256SUMS.txt` to a GitHub Release.

CI builds source commits and uploads a workflow artifact. Publishing a GitHub Release is a separate explicit action.

## Toolchain changes

Edit `scripts/toolchain.json` only after checking the official upstream release. Update the URL, version, and SHA-256 together. Never disable checksum verification to work around a failed download.

## Optional in-place update

The executable also accepts `--apply-update` when run from a different filename beside an existing `YouTubeTitleFixer.exe`. It validates the new build, requests a graceful exit of that exact application, replaces the executable, verifies the copy, and checks that the new process is ready. It keeps a rollback copy until the new process starts successfully.

Normal users can instead exit the old app and extract the new release into the same folder. The app has no network update mechanism.
