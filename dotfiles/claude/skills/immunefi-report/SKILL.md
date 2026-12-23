---
name: immunefi-report
description: Write an Immunefi bug bounty report for a confirmed finding - title, Brief/Intro, Vulnerability Details, Impact Details, Proof of Concept - with the PoC exported to a secret GitHub gist. Use when asked to write, draft or prepare an Immunefi report or submission, or to "write up" a finding from a bug bounty workspace.
---

# Immunefi report

Produces one Markdown report per finding, ready to paste into Immunefi's
submission form, plus a secret gist that holds the runnable PoC.

Never submit the report. Submission is the user's action.

## Before writing

1. Pick the finding. If the user says "the highest" or "the best", choose the
   one with the highest defensible severity on a listed asset, and say which
   one you chose and why in your reply.
2. Collect, from the workspace (findings log, PoC files, run logs), not from
   memory:
   - the program's exact impact wording and the listed asset the finding hits;
   - contract addresses, function names, file and line references;
   - every number the report will state, each traceable to a log or a command;
   - what was measured versus estimated, and every substitution the PoC makes
     (pranks, `vm.store`, mocked signers, synthesised state).
3. If the PoC has not passed in this workspace, or its log is missing, run it
   or say plainly that it is unverified. Do not describe an unrun PoC as passing.

## Report format

Save as `reports/<short-slug>.md` in the bug bounty workspace. Exactly these
parts, in this order:

```markdown
# <Title>

## Brief/Intro

## Vulnerability Details

## Impact Details

## Proof of Concept
```

### Title

One line: what breaks, where, and the consequence. Name the asset. No severity
label, no hype words.
Pattern: `<Root cause> lets <who> <do what> in <asset>, causing <impact>`.

### Brief/Intro

One short paragraph, three to five sentences: what the bug is, who can
trigger it, what it costs them, and what happens to users or the protocol if
it is exploited in production. A triager should be able to stop reading here
and still know the claim.

### Vulnerability Details

- The affected assets with addresses, marking which are listed in scope.
- The root cause, with the relevant code quoted from the DEPLOYED (verified)
  source, not just the repository branch, and file:line or explorer links.
- The attack as numbered steps, each one an action the attacker can really
  take, with the precondition that makes it possible (live state values).
- Why existing checks do not stop it.
- Why it is not a known issue, if that was checked, and how.

### Impact Details

- The program's impact category, quoted verbatim, and the severity it maps to.
- Concrete damage: who is affected, what they lose or cannot do, for how long.
- Attacker cost and profit motive, with the numbers.
- What the team can do to stop or undo it, and how fast. State this even when
  it weakens the report: triagers find it anyway, and leaving it out costs
  credibility.
- Limits of the claim: anything estimated, low usage of the asset, conditions.

Do not claim a higher category than the evidence supports. If two categories
are arguable, claim the lower one and give the argument for the higher one in
a sentence.

### Proof of Concept

- The secret gist URL.
- What each file in the gist is.
- Exact commands to run it, including required flags and environment
  variables (names only), and the expected runtime.
- The key lines of expected output, copied from a real run log.
- Every substitution the PoC makes, and why it does not help the attacker.

## Exporting the PoC to a secret gist

The PoC must be in a secret gist; the report links to it.

1. Read every file in full before publishing it. Do not publish a file you
   have not read in this session.
2. Scrub. The gist must not contain: RPC URLs or API keys, `.env` contents,
   private keys that are not throwaway test keys, local filesystem paths,
   usernames, emails, or unrelated findings. Grep for `http`, `/home/`, the
   user's name and `KEY` before publishing. Redact run logs the same way.
3. Make it self-contained: the test file(s), a minimal config (for Foundry, a
   `foundry.toml` that reads the RPC URL from an environment variable), a
   `README.md` with setup and run commands, and the redacted log of a real
   passing run.
4. Create it with the GitHub CLI. Gists are secret unless `--public` is given;
   never pass `--public`:

   ```sh
   gh gist create --desc "<neutral description>" README.md foundry.toml <test files> <run log>
   ```

   Keep the description neutral (no protocol name plus "exploit" in a way that
   advertises the bug). A secret gist is unlisted, not access-controlled:
   anyone with the URL can read it, so share the URL only in the report.
5. Verify: `gh gist view <id> --files` lists the expected files, and
   `gh api gists/<id> --jq .public` prints `false`.
6. Put the URL in the report and tell the user the gist exists, so they can
   delete it (`gh gist delete <id>`) if they do not submit.

If `gh` is not authenticated, stop and ask the user to run `gh auth login`;
do not fall back to a public paste service.

## Writing rules

- Plain, specific sentences. No "critical", "devastating", "trivially".
- Every number carries its unit and its source (measured in the PoC, read
  from chain on a date, or estimated).
- Past tense for what was run, present tense for what the code does.
- Addresses and identifiers in full at first mention.
- Say "stuck until the team acts" when that is true, not "lost".
- Keep the whole report readable in a few minutes; details live in the gist.

## Final reply to the user

Give the report path, the gist URL, the severity claimed with the quoted
impact category, and the weakest points a triager will press. Remind them
that nothing was submitted.
