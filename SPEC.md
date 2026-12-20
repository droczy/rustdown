# rustdown: what it is meant to be

## Purpose

rustdown is an open-source Markdown editor for macOS. It is for developers who write and read notes, longer documents and the documentation of projects and research. Linux is not promised and not ruled out.

It exists because no open-source editor combines these four:

- an editor of its own and, in addition, Neovim in an embedded terminal, each with a rendering beside the source that follows every change without a save
- single files anywhere on the disk and a folder as a vault (a file tree, search, links between files, a place for pasted images and documents), in one program
- safe handling of Markdown files from strangers
- purely local work on ordinary Markdown files that stay as they are

Markdown means GitHub Flavored Markdown, with math in LaTeX notation and Mermaid diagrams, both in the notation GitHub renders, so that a file stays readable elsewhere.

## Non-goals

- Sync, a cloud, a server or an account. Other tools, such as git or Syncthing, synchronise the files.
- Any network connection. A remote image is shown as a link, and a link opens in the browser when the user clicks it. A program that cannot reach the network can neither leak a file nor fetch what a hostile file names, and a check can show that from outside.
- A syntax of its own, hidden metadata, or a file that marks a folder as a vault. A vault is a folder and nothing else; what rustdown keeps for itself, such as settings or a search index, lives outside it. Every file stays fully usable in any other editor.

## Principles: the product

- Every file is treated as hostile, because it may come from a stranger and nobody can tell which file deserves trust: there is no trusted mode. Nothing in a document is ever executed, whatever it contains. This covers what rustdown does with a file, not what the user's Neovim and its plugins do with it.
- No text is lost, also while Neovim, git or another program changes the same file. A save is atomic (a temporary file, then a rename): the file on disk is the old version or the new one, never a mixture. If the file changed on disk since rustdown read it, rustdown asks instead of overwriting.
- A save changes only what the user edited: every other byte of the file stays as it was, and opening and saving without an edit changes none. Nothing is normalised or reformatted on the way; normalisation, if it ever comes, is an action the user starts. A diff then shows the user's change and nothing else.

## Principles: the work

- Agents write all the code, with Claude Code. Claude opens every pull request and merges none; the owner reviews and merges.
- No one reads every line an agent writes, so trust runs in a chain: the owner reviews claims (acceptance tests, contracts, properties), the machine checks the code against them, and mutation tests check that the tests notice a wrong line.
- Tests come before the code, so that every test has been seen to fail and none is fitted to code that exists. For a feature, the owner approves the tests before any code is written; no check can enforce that wait, so Claude waits. Every bug first gets a test that shows it.
- Expected results come from outside the code under test: from a published specification (for Markdown, the examples of the GFM specification), from a reference implementation, or from an example the owner approved. A result copied from the code's own output proves only that the code agrees with itself.
- Design by contract: first types that rule out invalid states, then executable preconditions and postconditions. A contract is a claim that every run checks, and it lets a fuzz run find wrong results and not only crashes.
- Checks only get stricter. Loosening one (a lower threshold, a skipped, deleted or weakened test, a disabled lint) is a pull request of its own, because the cheapest way to pass a check is to weaken it.
- Coverage is a floor, not a goal: it shows what no test ran, not what a test would catch.
- Checks run in three stages. Every pull request runs what finishes in minutes. A scheduled run does what takes hours (fuzzing, the full mutation run, benchmarks, proofs), and each finding becomes an issue that starts with a test. What no machine can judge, the owner judges: above all whether the editor is good to use, which shows only in using it.
- The threat model is a list of what a hostile file must not achieve, and every entry is a test. The owner reviews the list; the scheduled run attacks it.
- Formal proofs go where one mistake corrupts or loses text and the cases are too many to test: the index arithmetic of the text buffer and the cursor, and the steps of a save while another program changes the file.
- The core is Rust, and the macOS app around it is Swift. Whatever can be decided without a screen lives in the core, because that is where these checks reach and where a second platform would need it; the app shows state and passes input on.
- Every dependency arrives in a pull request of its own that says what it is for and what was considered instead: it is code that none of these checks cover, and it widens what a hostile file can attack.
- No comment in the code, unless a tool needs it or it gives a reason that neither names, types, contracts, tests nor the commit message can carry: a comment is a claim that nothing checks.
