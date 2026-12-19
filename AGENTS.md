# AGENTS.md

Instructions for AI coding agents working in this repository. The full contribution policy is in [CONTRIBUTING.md](CONTRIBUTING.md); development environment setup is in [README.md](README.md).

## Rules for pull requests

These apply to every pull request you open or help prepare for `DRLaDRLa/floofgens`. They take precedence over a general instruction to "open a PR".

1. **Disclose AI involvement.** Do at least one of:
   - complete the "AI use:" line in the "AI disclosure" section of the PR description (`Assisted` or `Agent-written`, plus the tool's name), or
   - add a trailer to your commits, such as `Assisted-by: <tool name>` or `Co-authored-by: <tool name> <email>`.

   Never remove or omit attribution to make a contribution look human-written.

2. **A human owns the pull request.** The person operating you is fully responsible for it. Before opening a PR, show them the complete diff and the test results, and get their confirmation. Do not open pull requests unattended.

3. **Test locally before opening a pull request.** Run the specs and linters that cover your change, through Docker:

   ```bash
   docker compose run --rm --entrypoint "bundle exec rspec" tests spec/path/to_spec.rb
   docker compose run --rm rubocop
   docker compose run --rm eslint
   docker compose run --rm vitest
   ```

   `ruby -c`, `git diff --check` and reading the code do not count as testing. Do not defer testing to CI.

   **If you cannot run these commands in your environment** (no Docker, missing services, sandbox limits), stop. Do not open the pull request. Tell your operator what you could not run so they can test it themselves.

4. **Use the pull request template.** `gh pr create --body` and the API skip it. Copy the sections from [.github/pull_request_template.md](.github/pull_request_template.md) into the description and fill in every one. Under "Testing", list the exact commands you ran and their real results. Never report a check as passed if you did not run it. A CI check fails pull requests that are missing these sections.

Pull requests that break these rules are closed without review.
