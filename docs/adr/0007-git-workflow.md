# ADR 0007: Git workflow

Status: accepted (2026-11-26)

## Decision
- `main`: stable, never pushed to directly. `develop`: shared integration branch. Feature branches are cut from `develop` and merged back by pull request after review.
- Branch names: `feature/<area>-<topic>` (areas: `core`, `engine`, `platform`, `ui`, `projects`, `templates`, `ci`, `docs`), `fix/<topic>`, `chore/<topic>`. Phase work uses `feature/phase-N-<name>`.
- Conventional Commits (`feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`) with scopes matching the areas above.
- A pull request into `develop` follows each phase and each substantial feature. Humans review and merge. No force-pushes, no history rewrites on shared branches.
- AI-assisted commits carry the trailer defined in `CONTRIBUTING.md`.

## Consequences
Two developers can work on disjoint folders and integrate through `develop`. Releases to `main` are deliberate and approved.
