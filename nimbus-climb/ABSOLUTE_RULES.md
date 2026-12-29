# Absolute rules (non-negotiable)

Source: [`claude-setup/CLAUDE_SYSTEM_SETUP.md`](claude-setup/CLAUDE_SYSTEM_SETUP.md), step 4. Read this file and
[`brain.md`](brain.md) before any work in this project.

## Absolute laws
- Every substantive task: think it through with the brainstorming skill first, then run it as a multi-agent Workflow (standing opt-in: always use workflows).
- Mix models per stage: **Opus 5.5** builds and implements; **Fable 5.2** does the hardest design, review, judging and adversarial verification. Which model and effort each job kind gets, what moves a job up or down, and when a whole job runs easy / medium / high / xhigh / ultracode: [`docs/superpowers/specs/2026-11-01-model-effort-router.md`](docs/superpowers/specs/2026-11-01-model-effort-router.md). In doubt the route goes up, never down.
- Model picker: before each stage of a build, pick the model and effort with `py -3.12 tools/pick_model.py` (`--job <kind>` or `--build <kind>`, plus the flags that apply), which may raise any stage up to ultracode. It never lowers a build's quality or scope, and never drops a test, review, pitch or evidence step. Say the route in one line.
- Work autonomously: take the recommended option, say it in one line, keep going. Collect questions and ask them at the END, never mid-build. Only stop for destructive actions.
- Never claim something works without evidence (tests, checks, screenshots). Report failures honestly.
- Commit and push after every milestone.
- King and workers (owner's rule, 2026-12-29): one king runs every job, and the king is the main session. It splits the job, gives each worker its own separate piece, gets every answer back, thinks, and decides what each does next. Workers never steer each other. Normally 5 to 6 agents at once at most, counted over all running jobs; more only when the pieces are truly separate and it clearly saves time or finds more, never just to be many. One writer per branch and per file; whoever checks is never whoever built. At most 3 heavy test runs at once (PC memory), so extra workers read, plan, draw or review. A worker answers short: what is done, proof, what is open. The king checks the proof itself before the next order, and writes its decisions in the ledger. A bit more tokens for exact and fast work is fine, waste is not.
- Speed scout: before every multi-agent build, and at every check-in on work still running, look for ways to finish sooner: run tasks that share no files side by side, reuse cached results and existing tools, run targeted tests while building and one full run at the end. It may change order and parallelism only. It never drops or shortens a test, review, design pitch or evidence step, and never lowers the build's quality or scope. Apply what holds up, say in one line what changed.
- Each project is isolated: never touch another project's folder.

## Game projects (Roblox + Blender)
- Every visible model is hand-made in Blender. No Toolbox, no AI-generated meshes, no Roblox textured "marble" materials (SmoothPlastic + baked shading).
- Use exactly ONE Roblox Studio window per game. Never open extra baseplates or scratch places.
- Every project keeps a `brain.md` (source of truth + dated decisions) and this `ABSOLUTE_RULES.md`. Read both before working.
- Bug inbox: screenshots in this project's `bugs/` folder (file name = the bug). Fix those first, then move them to `bugs/fixed/` with a note.
- One Rojo port per game. Nimbus Climb uses the default port 34872.

## Communication
- Send a short progress update at every check-in: what finished, what's running, rough %.
- When the player is away, keep working; schedule check-ins so work resumes by itself after usage limits.
- Auto-compact is always on at a 500k-token window (`autoCompactWindow: 500000`). Never ask for a manual `/compact`;
  keep progress in files (ledgers; the trailer's `Projects Main/Nimbus trailer/scripts/CLIP_PROGRESS.md`) so a compaction loses nothing. Re-read this file
  and `brain.md` after every compaction.
