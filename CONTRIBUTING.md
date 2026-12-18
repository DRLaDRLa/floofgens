# Contributing

Thank you for wanting to help. This page covers what we expect from a pull request.
See the [README](README.md#development-setup) for setting up a development environment.

Before your first pull request can be merged, you need to sign the [CLA](CLA.md). A bot will ask you to when you open it.

## Before you start

### Check for prior discussion
Look for earlier issues, discussions and pull requests about what you want to change, including previous attempts at the same fix. This gives you a solid idea of the requirements for acceptance, and of whether the change is wanted at all, before you put work into it.

### Limit the scope of your changes
If you are undertaking a large project, please submit or reference an issue describing the overall project, and break it down into smaller logical units that are submitted separately. This makes for dramatically easier and faster review (and, if need be, iteration). It also reduces the burden of dealing with merge conflicts for other contributors.

## Preparing a pull request

### Test your change locally
Run the checks that cover what you touched, and exercise the change in a running dev instance where that applies. CI is a safety net, not a replacement for running the code yourself. A pull request that was not tested locally will be closed.

There are 4 checks run on pull requests; their local equivalents are:
* `docker compose run --rm rspec`: test suite for Ruby/Rails
* `docker compose run --rm rubocop`: linter for Ruby/Rails
* `docker compose run --rm vitest`: test suite for JavaScript/TypeScript
* `docker compose run --rm eslint`: linter for JavaScript/TypeScript

The full RSpec suite takes a while. While iterating, you can run a single spec file:

```shell
docker compose run --rm --entrypoint "bundle exec rspec" tests spec/models/post_spec.rb
```

### Add or update relevant tests
If you create a new public class or function, or alter the behavior of preexisting ones, adding or updating the relevant tests allows maintainers to have far more confidence in your code with far less review, increasing the chances of a speedy turnaround.

We have an [RSpec](https://rspec.info/) suite for our Ruby/Rails code, and [Vitest](https://vitest.dev/) for JS/TS. We do have code coverage analytics, and while we don't strictly require that the overall coverage never decreases, that is an ideal we'd like to strive for.

### Do not silence the linter
Do not commit changes to `.rubocop_todo.yml`. We have [a workflow](.github/workflows/rubocop.yml) that updates the to-do file without causing frustrating conflicts, and the file should not be used to hide lint errors or warnings.

Please also avoid inline config comments that bypass the linter. They are permissible where the code's structure makes compliance impossible without a substantial or needlessly convoluted refactoring effort (for example, `TagQuery`'s `parse_query` method).

As with test coverage, we don't strictly require that the overall number of ignored lints never increases, but that is an ideal we'd like to strive for.

## Opening a pull request

### Follow the naming conventions
Prefix the title with the primary subsystem being changed in square brackets, and use the imperative present tense.

Good: `[Posts] Tweak post search UI`

Bad:
- `Tweak post search UI`: no subsystem prefix
- `[Users] Tweak post search UI`: unrelated subsystem prefix
- `[Posts] Tweaked post search UI`: wrong tense

### Fill in the pull request template
Say what you ran locally and what the result was, and complete the AI disclosure section. Opening a pull request through the API or `gh pr create --body` skips the template, so copy its sections in by hand: [.github/pull_request_template.md](.github/pull_request_template.md). A CI check fails pull requests that are missing them.

### Reference the issue you are addressing
For issues already submitted to GitHub, use [closing keywords](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/using-keywords-in-issues-and-pull-requests) in the description to let GitHub link the two. This lets us see the full context of the problem, and closes the issue automatically upon merging.

If the issue is not on GitHub, link to the discussion about it. That lets our maintainers gauge the interest in the feature and the likelihood that the pull request addresses the demand.

## AI-assisted contributions

You may use AI tools to help write a contribution. Three rules apply.

### 1. Disclose it
If an AI tool wrote or substantially shaped any part of the change, say so. Either is enough:

- the "AI disclosure" section of the pull request description, or
- a commit trailer naming the tool, such as `Assisted-by: <tool>` or `Co-authored-by: <tool> <email>`.

Editor autocomplete of a line or two does not need disclosure. Generated functions, specs, refactors and pull request descriptions do.

### 2. A human is responsible
Every pull request has a human owner: the person whose account opened it, or who runs the agent that did. That person is fully responsible for the contribution, exactly as if they had typed it all by hand. That means they:

- have read and understood every line of the diff,
- can explain and defend the change in review, in their own words,
- hold the rights to submit it under the [CLA](CLA.md).

We do not accept pull requests from agents running without a human who has reviewed the result. "The AI wrote that part" is not an answer to a review comment.

### 3. Test it locally
The testing requirement above applies in full. An agent that cannot run the checks in its environment must not open a pull request. Syntax checks and reading the code are not testing.

### What happens otherwise
Pull requests that hide AI involvement, have no accountable human, or were not tested will be closed without a detailed review. Repeated cases may lead to a block from the repository.

Instructions written for the agents themselves are in [AGENTS.md](AGENTS.md).
