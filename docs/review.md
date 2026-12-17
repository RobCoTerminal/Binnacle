# Reviewing a change before it goes to CI

A CI run costs an hour, and a fault it finds costs the owner a day, so a change that will start a run gets a review first: by agents that didn't write it, each finding checked again by one that tries to refute it. This is what they look for. It's Claude's default way of working, and the owner can change it.

## What counts as a fault here

- **The owner's words broken.** Anything that goes against what he has asked for (`CLAUDE.md`, "Direction comes from the owner", and `docs/decisions.md`), or a choice of Claude's presented to him as a rule.
- **A build break.** Anything Xcode's Swift 6 build would reject: types, actor isolation, `Sendable`, region-based isolation. `scripts/check.sh types` catches most of it; name the stand-in when it can't.
- **A wrong result.** A bug the code shows, with the input that triggers it.
- **Privacy.** Data that leaves the phone without the reason the README gives, the owner's own details anywhere in the repo, a key or secret in the repo, CI or a log.
- **Apple and the law.** App Review Guidelines, Google's and Apple's map terms, attribution. Cite the clause.
- **Layout at the edges.** The iPhone SE, the largest text sizes (AX3 and AX5), Bold Text, Increase Contrast, Reduce Motion and Reduce Transparency, and VoiceOver's sentences.
- **A test changed without a reason.** A test that was changed or deleted must name the owner's call it now follows or the bug it now covers.

## What a finding needs

- A file and line, and for a visual fault the shot and a measurement in it.
- For an Apple, Google or legal point, the document it rests on.
- A finding that is only a preference isn't one.

## Rounds

- Nits are capped at five a review, and fixed only when the fix is trivial.
- A fix is re-reviewed on its own: the fix, not the whole change again.
- Skip the art masters (`design/art/`), the long specs (`docs/metal-spec.md`, `docs/engraver-brief.md`) and generated files unless the change is in them.
- `Binnacle/Design/Brass.metal`, `TurnedBrass.swift` and `docs/metal-spec.md` belong to another change: report, don't fix.

## After the run

Write down what the run should show before it runs ("Expected in the next run", in `docs/log.md`), and what it showed once it has ("Seen in run N"). A fault the shots show twice is a pattern worth a check that fails on its own, such as Apple's accessibility audit for text that overflows.
