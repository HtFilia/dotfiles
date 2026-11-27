---
name: plan-milestones
description: The user's way of scoping and building non-trivial work — interview with numbered questions, a milestone plan M0…Mn with risks, decisions recorded in the repository's CLAUDE.md, then milestone-by-milestone implementation on stacked branches. Use when the user asks to plan, audit then improve, design a framework, or "propose a plan before implementing", and when resuming such a plan.
---

# Plan in milestones

## 1. Understand before asking

Read the code, README, CLAUDE.md or AGENTS.md, and the live app if there is
one. Don't ask what the repository already answers.

## 2. Interview

- One message, questions numbered, each with 2–4 options and your
  recommendation marked, so the user can answer "1. A 2. yes 3. your call".
- For taste questions, render options instead of describing them
  (`options-lookbook` skill).
- The user often adds constraints in the answers (for example "keep it
  modular for later workflows", "AZERTY"). Carry them into the plan
  explicitly.

## 3. Plan

- Context (what exists, machine constraints), a decisions table, then
  milestones M0…Mn. M0 is usually a safety net (tests or snapshots of current
  behaviour when changing an existing app).
- Each milestone: goal, biggest steps, what may deviate during
  implementation, what deserves more thought, how it is verified. Each one
  ships on its own; mark one-way steps (data deletion, migrations) and deploy
  them alone.
- Long plans the user will look at again: publish as an artifact page.
- Stop and wait for approval.

## 4. Record decisions

Write the agreed decisions, with the date and the user's reason, in the
repository's `CLAUDE.md` under `## Decisions` (create the file if needed;
`new-project` for a new repository). For work with no repository, use memory.
Don't re-ask a recorded decision.

## 5. Implement

- "Go ahead" or "up to Mn" covers all those milestones: don't stop between
  them except for something only the user can do (sudo, a key, a taste
  choice, running a heavy process).
- One branch per milestone, stacked (`topic/m0-…`, `topic/m1-…`), a
  Conventional Commit (or the repository's convention) per working step.
- At the end of each milestone, verify it (type check, tests if the project
  is validated, run the app) and report in two or three lines.
- When the user's feedback changes a decision, update `## Decisions` in the
  same commit as the change.
