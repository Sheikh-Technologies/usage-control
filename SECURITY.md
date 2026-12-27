# Security & Privacy Policy

## Local-First by Design
- **Usage-control** runs 100% locally on your Mac.
- It reads **metadata only** (model names, token counters, quota percentages, reset timestamps, local skill names).
- It **never** stores prompt text, model responses, API keys, or secrets in `config.json` or `metrics.sqlite`.
- Local storage (`~/Library/Application Support/UsageControl/`) is created with owner-only permissions (`0700` directory, `0600` files).
- External network calls: **none**.

## Reporting a Vulnerability
Please report security issues privately before public disclosure via GitHub Security Advisories or by contacting the maintainer.
