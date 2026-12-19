# Migrations

- `20261219170000_baseline_snapshot.sql` is a reconstructed baseline from the live schema observed on 2026-12-19.
- It is not the original sequence of manual SQL changes.
- Do not execute it against the existing project. First register it as applied as documented in `../../docs/MIGRATIONS.md`.
- Future changes must be new timestamped migration files and immutable after application.
