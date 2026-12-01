# Phase 1: automatic checks on every change

A plain-language note on what this phase added, why, and how to talk about it. The formal record is
[ADR 0001](../adr/0001-ci-quality-gates.md).

## Words you'll need

- **CI (continuous integration):** a robot that runs checks every time code is pushed. Here it's
  GitHub Actions, configured in `.github/workflows/ci.yaml`. If a check fails, the pull request shows a red X.
- **Pull request (PR):** a proposed change, reviewed before it's merged into `main`.
- **Lint:** a program that reads code and flags mistakes and sloppy patterns, like an unused import or a
  variable named `l` that looks like `1`.
- **Formatter:** rewrites code into one consistent layout, so nobody argues about spacing.
- **ruff:** one fast tool that does both linting and formatting for Python.
- **Test coverage:** the percentage of code lines that the tests actually run. 87% means 13% of lines are
  never exercised by any test.
- **Commit SHA:** the unique ID of a commit, a 40-character hash like `3d3c42e5...`. It always points at
  exactly the same code. A tag like `v4` can be moved to different code later.
- **Dependabot:** a GitHub bot that opens a PR when a library you use releases a new version.

## What changed

1. **ruff runs on every PR.** Code that isn't formatted or has lint errors fails the check.
2. **Coverage can't drop below 85%.** If someone adds code without tests and coverage falls, CI fails.
3. **The three test jobs became one "matrix" job.** That's one recipe that runs three times, once per service,
   instead of three copies of the same YAML.
4. **CI actions are pinned to a commit SHA, not a tag.** If someone hijacks a popular action and moves its `v4`
   tag to malicious code, this repo keeps running the exact code that was reviewed.
5. **The CI token is read-only by default.** A compromised step can't push code.
6. **Dependabot checks weekly** for updates to Python libraries, Docker base images and CI actions.
7. **A real bug was fixed.** Tests could load your real `.env` keys and hit the live Linear and Slack.
   Each `tests/conftest.py` now blocks that.

## Why it matters

Without these checks, quality depends on someone remembering. With them, the rules are enforced
automatically on every change. That's the core idea of platform work: make the right thing the default.

## How to explain it in an interview

> "Every pull request runs lint, format and tests in GitHub Actions, with a coverage floor so quality can only
> go up. I pinned third-party actions to commit SHAs and gave the CI token read-only access, because the CI
> pipeline is part of the supply chain: if it's compromised, everything it builds is. Dependabot keeps dependencies
> current in small weekly batches instead of one scary upgrade a year."

Likely follow-up questions:

- **Why 85% and not 100%?** Past about 85%, you're testing screen layout code, which proves little. The floor
  protects the business logic.
- **Why ruff over flake8/black?** One tool, one config, much faster. Fewer moving parts.
- **What's the downside of SHA pinning?** It's unreadable. That's why each pin has a `# v7.0.1` comment, and
  Dependabot updates both.

## Try it yourself

From `services/quote-desk` on your laptop:

```
pip install -r requirements-dev.txt ruff==0.17.6
ruff check ..
python -m pytest -q tests --cov=quote_desk
```

Then rename a variable to `l` in `quote_desk/quote.py` and run `ruff check ..` again to watch it fail.
