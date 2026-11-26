# Contributing

Please open an issue describing the exact input, expected output, and supported application involved. Use synthetic examples; do not post private clipboard contents or account data.

Build with `py scripts/build.py` on Windows and include the result when proposing a change. Run `--desktop-tests` manually for changes to F8 handling or clipboard restoration. That test operates a dedicated Notepad document and must not be run while typing in other applications.

Keep these behaviors intact:

- No runtime network requests, account credentials, browser automation, or automatic saving/publishing.
- Preserve the clipboard and verify focus/selection before replacement.
- Do not infer product names, languages, or title fields.
- Keep current-user startup opt-in and removable without administrator privileges.
- Exclude runtime data, logs, secrets, videos, and personal machine paths from commits.

Contributions are submitted under the project's GPL-2.0-only license.
