---
description: Format and style requirements for writing rule files
globs: [".claude/rules/**/*.md"]
paths: [".claude/rules/**/*.md"]
alwaysApply: false
---

# Rule for Rule

- **Short and concise** — target under 300 words per rule file. If it grows past that, split into a new file rather than padding one.
- **Frontmatter required** — every rule file starts with:
  ```yaml
  ---
  description: Short description (≤10 words)
  globs: ["**/*.swift"]
  paths: ["**/*.swift"]
  alwaysApply: false
  ---
  ```
  `description` summarizes the rule in ten words or fewer. `globs` lists the file patterns the rule auto-activates on in Cursor (`[]` if never auto-activated). `paths` repeats the same list for Claude Code, which ignores `globs`. `alwaysApply: false` makes Cursor attach the rule only by `globs`.
- **One concern per file** — don't mix unrelated topics; split instead.
- **Prefer merging into an existing file over creating a new one** when the new rule shares topic and glob with an existing file. Only split into a new file when the topic is genuinely distinct or the merged file would exceed the length limit.
- **Actionable, not descriptive** — state the rule ("Never store money as `Double`"), not background theory. Link to `docs/` for deeper context instead of inlining it.
