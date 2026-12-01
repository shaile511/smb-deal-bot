# 1. CI quality gates: ruff, a coverage floor, pinned actions, Dependabot

- Status: accepted
- Date: 2026-12-01

## Context

CI already ran pytest, built the three images and validated the Helm chart. It did not check
style or lint, did not measure coverage, ran the same job three times as copy-pasted YAML, and
referenced actions by moving tags (`@v4`). Nothing kept dependencies current.

## Decision

1. **ruff for lint and format**, one `ruff.toml` at the repo root for all services. Rules: pycodestyle,
   pyflakes, isort, bugbear, pyupgrade, simplify. Line length 120, owned by the formatter.
2. **Coverage floor of 85%** per service, enforced with `--cov-fail-under`. Today's lowest is
   Lead Radar at 86.5%. The table is written to the run's summary page.
3. **A matrix job** replaces the three copied service jobs.
4. **Actions pinned to commit SHAs**, with the version in a comment. Least-privilege `contents: read`
   token. A new push cancels the older run on the same branch.
5. **Dependabot**, weekly and grouped, for actions, pip and Docker base images.
6. Tests stub `load_dotenv()` so they can never read a developer's real `.env` and call live services.

## Alternatives rejected

- **black + flake8 + isort**: three tools and three configs for what ruff does in one, roughly 100x faster.
- **mypy now**: worth doing, but the code was not written with types in mind and the first pass would be
  mostly `# type: ignore`. Revisit when a service grows an API layer.
- **A 90%+ floor**: would force tests on Streamlit layout code, which proves little. 85% guards the logic
  without rewarding coverage for its own sake.
- **Renovate**: more powerful, but Dependabot is built in and needs no app install.

## Consequences

- A PR that is unformatted, lowers coverage below 85%, or adds an unused import fails CI.
- One large formatting commit; it is listed in `.git-blame-ignore-revs` so `git blame` skips it.
- Pinned SHAs are unreadable on their own, so each carries its version as a comment and Dependabot bumps both.
