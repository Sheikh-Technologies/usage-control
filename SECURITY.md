# Security & Privacy Policy

## Local-First by Design
- **Usage-control** runs 100% locally on your Mac.
- It reads **metadata only** (model names, token counters, quota percentages, reset timestamps, local skill names).
- It **never** stores prompt text, model responses, API keys, or secrets in `config.json` or `metrics.sqlite`.
- Local storage (`~/Library/Application Support/UsageControl/`) is created with owner-only permissions (`0700` directory, `0600` files).
- External network calls: **none** in background or telemetry. The optional Git skill importer only connects over HTTPS to allowlisted hosts (`github.com`, `gitlab.com`, `raw.githubusercontent.com`) when explicitly triggered by the user, with git hooks and file protocols disabled (`core.hooksPath=/dev/null`, `protocol.file.allow=never`), size limits, and secret-pattern rejection.

## Reporting a Vulnerability
Please report security issues privately before public disclosure via GitHub Security Advisories or by contacting the maintainer.
