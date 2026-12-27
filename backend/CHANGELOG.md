# Backend changelog

Only backend changes are recorded here. See the [root changelog](../CHANGELOG.md) for project-wide history.

## Unreleased

### 2026-12-27

#### Changed

- Backend instructions now follow the project workflow for automatic commits and verified GitHub pushes.

### 2026-10-31

#### Added

- SvelteKit 3 / Svelte 5 TypeScript application using npm, Sveltewind, Tailwind CSS 4, and the Node adapter.
- Private Atlas environment configuration, a reusable Mongoose connection, and a setup page with an explicit database ping action.
- Component conventions: prefer `sveltewind/components`, place shared application components in `src/lib/components/`, and keep route-specific components beside their routes.
- Insert-only Mongoose models for quadrant recipes, shared boundary sites, and world identity, with unique-key arbitration for concurrent discovery.
- Acquisition API accepting 1–9 explicit missing coordinates without expanding requests into a neighborhood; moving east from an acquired 3×3 requests only three new quadrants.
- Discovery-driven weighted meadow, forest, and rare heath sites, continuous biome and elevation fields, and stable nonblocking landmarks. Prototype settings are 800-meter quadrants and difficulty 1.
- Asset manifest and immutable revision download endpoint with SHA-256 identity checks.
- Read-only management map and recipe inspector, plus explicit generation of missing coordinates.
- Godot-facing API documentation, JSON request schema, public recipe types, and reference terrain evaluator.
- Unit tests, isolated Atlas integration tests, and production HTTP tests, including full server restart persistence.
- This backend-specific changelog.

#### Changed

- Backend instructions require maintaining both this changelog and the project-wide changelog.
- Backend instructions require a suggested Git commit message prefixed with `fix: `, `feat: `, or `refactor: ` when finishing work, without committing.

#### Fixed

- Oversized request bodies are discarded without cancelling the incoming stream, preserving clean validation responses.
- Production form origin configuration uses SvelteKit 3's `paths.origin`.
- Explicitly installed `@lucide/svelte`, required by Sveltewind's public component exports.
