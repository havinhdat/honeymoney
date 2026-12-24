---
description: Data storage, model and sync rules
globs: ["**/*.swift"]
paths: ["**/*.swift"]
alwaysApply: false
---

# Persistence

- **Read `docs/decisions/0001-data-sync.md` before you add storage code.** If its status is Open, ask the user to decide first.
- **Access storage only through a repository protocol.** Views and domain types must not import the storage framework.
- **Keep models compatible with CloudKit:** give each attribute a default value or make it optional, make each relationship optional with an inverse, and do not use unique constraints or the `deny` delete rule.
- **Give each record a `UUID`** and find duplicates in code.
- **Record which person paid** on each expense.
- **Never delete or rename a stored field** after the schema is in CloudKit production. Add a new field.
- **Test each schema migration** with data from the previous version.
- **Use an in-memory store** for tests and previews.
