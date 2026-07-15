# Repository guidance

## Skill maintenance

When you create, edit, rename, move, or delete a skill under `skills/`:

1. Update the root `README.md` so its skill index reflects the current skill set.
2. Inspect `skills/pbip-visualization-skill-creator/SKILL.md` and add any reusable lesson discovered while making the skill. If there is no reusable lesson, leave it unchanged after the review.
3. Run `.codex/hooks/validate-skill-maintenance.ps1` before handoff.

The project-local Codex hook supplies a reminder after skill edits and blocks turn completion if the README index is incomplete or the meta-skill is absent.
