# rustdown

A Markdown editor. The name is a working title.

## What is documented, and where

Deliberately little: what can be looked up in the code, in `git log` or on GitHub is looked up each time and not written down a second time.

| What | Where |
|---|---|
| What the product is meant to be, where no code says it: purpose, non-goals and principles with their reasons | `SPEC.md`, at most 60 lines. Every change to it is a pull request of its own, which the repo owner approves by merging it. |
| Commands and gotchas of this project that cannot be looked up | `CLAUDE.md`, which Claude Code loads at the start of every session and which loads `SPEC.md`. At most 30 lines. |
| What this repo is, how to build and check it, what is documented where, the rules and what enforces them | `README.md` |
| The intended behaviour of a feature | Its tests |
| The reason for a line | Names, types, contracts, tests and the commit message. A comment next to the line only where a tool needs one or where none of these can carry the reason. |
| The reason for a change, and what was rejected | Its commit message and the description of its pull request |
| Open work: features, bugs, ideas | GitHub issues. An issue for a feature records only what is to be done, including what is still to be decided. It plans no implementation: how something is built is settled in the pull request that builds it. The pull request that does the work closes its issue. |
| What changed for users | Release notes, generated from the commit messages |
| Architecture, current state, roadmap, plans | Nowhere; looked up in the code, `git log` and `gh` |

## Workflow

Claude opens every pull request and merges none; the owner reviews and merges.

Tests come before the code. A feature takes these steps:

1. In the issue, the owner describes what they want. Claude adds acceptance criteria as concrete examples, and the owner confirms them.
2. Claude opens a draft pull request that holds only tests and what they call, in commits of type `test`. What they call is declared and not yet written: types and signatures, with `todo!()` where the code will be. The tests fail, because the code does not exist yet.
3. The owner reads the tests and the declared interface and approves or corrects them.
4. Only then Claude writes the code into the same pull request, without touching the approved tests. A test for a detail of the implementation arrives the same way: a `test` commit first, then the code.
5. When every check passes, the owner merges.

A bug takes one pull request: first the test that shows it, then the fix, with no approval in between, because the bug report already says what should hold. A refactoring changes no behaviour and therefore no test.

`tests.txt` ties these steps to the checks. It names every test, and a line that ends in `fails` says that its test is expected to fail. The checks hold every commit to these rules:

- A test passes, unless `tests.txt` expects it to fail, and then it has to fail. Every test that `tests.txt` names runs, and it names every test that runs. So a new test has been seen to fail before its code existed, and no test stops running unseen.
- A test enters `tests.txt` in a `test` commit, as one that is expected to fail. Only a `feat` or `fix` commit can say that it no longer is, and each of them says so of at least one test.
- Only a `test` commit changes a test. Besides tests and `tests.txt` it changes Rust and Swift sources, for the declarations, and nothing else.
- A test lives in a file of its own: in a directory called `tests`, in a file called `tests.rs` or in `app/smoke`. That is how a check tells a test from code.
- `main` takes no state in which a test is expected to fail, and none that holds a `todo!()`.

The ruleset described under Checks lets a change reach `main` only through a pull request, and the pull request merges only after `check` has passed. No check enforces the rest:

- Who opens a pull request and who merges it: Claude works with the owner's GitHub access, so GitHub cannot tell the two apart.
- That a `test` commit adds declarations to the sources and no code, and that it leaves an approved test as it was: no check reads the code.
- The wait for the approval in step 3: no check can enforce it, so Claude waits.

## Checks

`./check.sh` runs every check and stops at the first one that fails:

- the shell scripts: syntax, `shellcheck` and `shfmt`, and `ci/test-the-checks.sh` runs those that judge tests and commits on cases with a known outcome
- the line budgets of `SPEC.md` and `CLAUDE.md`
- the Rust code: `rustc` is the version that `rust-toolchain.toml` pins, `cargo fmt` finds nothing to change, the compiler and `clippy` give no warning, and the tests end as `tests.txt` expects
- the dependencies: `cargo-deny` finds every crate that rustdown is built or tested with on the list in `deny.toml`, in one version, from crates.io and under a licence that `deny.toml` allows; and the Xcode project names no Swift package
- on macOS, the app: `swift format` finds nothing, the app and its UI tests build without a warning, the built app is for arm64 only and for macOS 27.0 and later, and the smoke test, which starts the app and quits it, ends as `tests.txt` expects
- a scan of the working tree for secrets with `gitleaks`

The list in `deny.toml` names rustdown's own crates too. A crate that it does not name fails the check, also one that arrives as the dependency of another crate or with an update, so no crate arrives unseen. That a dependency arrives in a pull request of its own, as `SPEC.md` asks, is a rule that no check enforces.

While `tests.txt` expects a test to fail, a parameter that nothing uses is no warning: a function that is only declared has nothing to use it for. Once it expects none to fail, `todo!()` is an error.

The smoke test drives the app on the screen: it brings the app to the front, clicks and types. So it needs Xcode and an unlocked session, and macOS can ask for a password before it lets a test do that (`automationmodetool` shows the setting).

`./check.sh --fast` leaves the smoke test out, and the cases for the scripts while no script in `ci` or `hooks` differs from the last commit. It says so in its last line. It exists for the `pre-commit` hook and refuses to run on GitHub.

Two git hooks run in a clone once it has activated them:

```sh
git config --local core.hooksPath hooks
```

- `pre-commit` scans the staged changes for secrets and runs `./check.sh --fast`, which looks at the working tree and not only at the staged changes. A commit then takes seconds and leaves the screen alone; a change that breaks the smoke test is stopped by `./check.sh` and on GitHub, not by the hook.
- `commit-msg` rejects a message whose header is not a Conventional Commits header: `type(scope): description`, lower case, at most 72 characters. It also rejects a commit that breaks a rule for its type, such as a `feat` commit that changes a test.

On GitHub, the workflow `check` runs for every pull request and for every push to `main`, once on Linux and once on macOS. Each run installs `shellcheck`, `shfmt`, `gitleaks`, `cargo-deny` and the Rust toolchain at pinned versions, verifies their checksums and runs `./check.sh`, for a pull request once for each of its commits. The run on macOS selects Xcode 27.3 before that, one of the versions that the runner holds. For a pull request it also checks the title, and the header and the rules for every commit as the `commit-msg` hook does. The job `check` passes only if both runs passed and `tests.txt` expects no test to fail. So on a pull request that holds only tests, both runs pass and `check` fails. In a clone, the checks use the tools as they are installed there, so the versions of the first four and of Xcode can differ from the pinned ones; the version of `rustc` cannot, because `./check.sh` compares it with `rust-toolchain.toml`.

A ruleset protects `main`: a change arrives only through a pull request, the pull request merges only after `check` has passed on a branch that is up to date with `main`, and the branch can be neither force-pushed nor deleted.

Every other rule in the table above is one that no check enforces.
