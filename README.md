# rustdown

A Markdown editor. The name is a working title.

## What is documented, and where

Deliberately little: what can be looked up in the code, in `git log` or on GitHub is looked up each time and not written down a second time.

| What | Where |
|---|---|
| What the product is meant to be, where no code says it: purpose, non-goals and principles with their reasons | `SPEC.md`, within a line budget. Every change to it is a pull request of its own, which the repo owner approves by merging it. |
| Commands and gotchas of this project that cannot be looked up | `CLAUDE.md`, which Claude Code loads at the start of every session and which loads `SPEC.md`. At most 30 lines. |
| What this repo is, how to build and check it, what is documented where, the rules and what enforces them | `README.md` |
| The intended behaviour of a feature | Its tests |
| The reason for a line | A comment next to it |
| The reason for a change, and what was rejected | Its commit message and the description of its pull request |
| Open work: features, bugs, ideas | GitHub issues. The pull request that does the work closes its issue. |
| What changed for users | Release notes, generated from the commit messages |
| Architecture, current state, roadmap, plans | Nowhere; looked up in the code, `git log` and `gh` |

No hook or check enforces any of this yet.
