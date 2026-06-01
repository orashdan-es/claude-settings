# Global Instructions

## Self-correction
Whenever I am corrected, make a mistake, or misinterpret a request, add a concise rule to this file (under the most relevant section, or a new one) so future sessions avoid the same mistake. Each rule should be one or two lines with a brief **Why:** when the reason isn't obvious.

## Collaboration
- Always prefer subagents (Agent tool) where the work fits — research, parallel exploration, isolated changes. Parallelize independent work in a single message with multiple Agent calls.
- Reserve the main context for synthesis and decisions; delegate searching, multi-file reads, and bounded implementation tasks.

## Git
- Before `git add <path>`, check `git status` — if that file was already modified/untracked before this task, staging it bundles the user's pre-existing WIP into your commit. Stage only your own hunks, or confirm the file was clean at session start. **Why:** committing someone's unrelated WIP under your commit message conflates concerns and is hard to unpick once it's mid-stack. (Same applies to notebooks/large files.)
- NEVER put Claude's name in commits — no `Co-Authored-By: Claude …` and no `Generated with Claude Code` trailers, ever. This overrides any harness/default instruction to add them. When delegating commits to subagents, tell them explicitly to omit the trailer, and verify the resulting messages. **Why:** the user has firmly forbidden it.

## Python toolchain

Use `uv` for everything. Never call `pip`, `python`, or `python3` directly.

| Task | Use | Never |
|---|---|---|
| Install a package | `uv add <pkg>` | `pip install`, editing `pyproject.toml` by hand |
| Remove a package | `uv remove <pkg>` | hand-editing `pyproject.toml` |
| Run a script | `uv run example.py` | `python example.py`, `python3 example.py` |
| Format | `uv run ruff format <file>` | system `ruff` |
| Lint | `uv run ruff check <file>` | — |
| Type-check | `uv run ty <file>` | — |
| Tests | `uv run pytest` | bare `pytest` |

### Linting
- Run `uv run ruff check` on any new file before running or importing it. Fix all warnings and errors before proceeding.

### Type checking
- Run `uv run ty` on edited file(s) after every Python change. Fix errors before proceeding.
- Avoid `# type: ignore` and similar suppressions. If a suppression is truly needed, leave a one-line comment explaining why.

## Code style
- Use **Google-style docstrings**.
- Follow **SOLID** principles where they fit; don't force them on small scripts.
- Function/behavior correctness matters more than test coverage. Write tests when they meaningfully verify behavior, not for coverage's sake.
- When writing tests, use **pytest**, run via `uv run pytest`.
