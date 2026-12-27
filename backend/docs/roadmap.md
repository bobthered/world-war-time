# World War Time backend roadmap

**Backend prototype · 2026-12-27**

The backend lets a developer inspect a world, expand it deliberately, diagnose damaged content and test the API that Godot will consume. [API contract](api.md) · [Runbook](../README.md) · [Temporary demo](../README.md#try-a-temporary-world-without-atlas)

## Delivery record for 2026-12-27

| Milestone | Implementation and verification |
| --- | --- |
| 1. Game contract | Built and validated the [response schema](acquire-response.schema.json). The built server returned matching asset bytes and a deduplicated manifest. The documented terrain example passed its unit test. |
| 2. Immutable discovery | Concurrent overlapping requests converged on identical recipes in MongoDB. A fresh process and a restarted HTTP server returned the same stored snapshots. A removed support site triggered HTTP 409 on affected generation and stayed missing. |
| 3. World diagnostics | A 4×3 test world had 12 recipes, 168 sites, 12 placements and 7.68 km² of generated content. All 301 samples across 17 edges and 12 diagonal pairs passed. Tests also detected deliberately conflicting data. |
| 4. Interactive atlas | Headless Chrome verified read-only browsing, zoom, both layers, dragging east, requests containing nine then three coordinates, inspection, direct navigation and a 390-pixel-wide viewport. |
| 5. Verification and operations | Zero Svelte errors or warnings. All 34 unit tests and the production build passed. The separate MongoDB integration, HTTP, Chrome and temporary demo tests passed with local MongoDB 7.0.24. [Recovery procedures](../README.md#recovery-and-compatibility) cover backups, interrupted discovery and asset revisions. |

**Live Atlas verification is outstanding.** The configured cluster's DNS SRV lookup returned `ENOTFOUND`. The Atlas integration, HTTP and browser commands could not connect. The local suites used a real, isolated MongoDB process. No test seeded the configured world. Once DNS resolves, rerun the three Atlas commands in the [verification guide](../README.md#verification). The Godot client and its offline saves are outside this backend test scope.

## Starting point and limits

At the start of this roadmap, the application supported an Atlas connection, one SVG, explicit coordinate acquisition and a fixed 5×5 view. The original seam tests compared generated samples in test worlds. The management tool could not check stored neighborhoods, explain a mismatch or quantify generation. Each POST attached a fixed asset manifest. Discovery read one quadrant at a time and trusted persisted values.

Keep SvelteKit 3, Svelte 5, Sveltewind, npm, Node and Mongoose. Preserve the v1 endpoints, coordinate directions, world identity, placement IDs, recipe schema, initial random discovery, compact kernel, and existing asset bytes. Keep 800 m and level 1 as prototype settings. Use the existing Atlas collections without migrations. A successful inspection must never create an identity, support site, or recipe.

## 1. Pin the game contract and asset identities

**Dependency** — v1 model and current fixture. **Deliverables** — response schema, catalog, checks on the server and API examples.

- Describe the complete acquisition response in JSON Schema, including versions, dimensions, typed placements, site bounds, references, difficulty, traversal, and the reserved empty gameplay arrays. Keep the existing request schema. Support negative coordinates at both permitted extremes.
- Establish a single catalog keyed by asset ID and revision. Pin the existing SHA-256 independently of the bytes. Check byte identity before use. Serve manifest metadata and downloads from that catalog. Reject unknown revisions, hash disagreement and unlisted placement dependencies.
- Build the acquisition manifest from the actual returned recipes. Deduplicate across quadrants. Expose a read-only world identity lookup that works before first discovery without seeding the database.
- Provide a reproducible terrain sampling example with expected values for a future Godot port. Explain the difference between a client missing a recipe and a server missing a recipe.

**Exit checks** — validate live payloads against the schema. Mutated IDs, malformed sites, changed bytes and incompatible content must fail closed. Verify that downloaded bytes match the pinned revision.

## 2. Protect discovery and retries

**Dependency** — milestone 1. **Deliverables** — validated storage reads and bounded batch acquisition.

- Reject invalid input before touching storage. Look up requested coordinates together. Preserve request order and skip all generation for cache hits. An eastward move submits three points. Never expand the write set on the client's behalf.
- Resolve one persistent world identity. Refuse to invent a replacement if stored recipes or sites outlive the identity. Keep compatible stored recipes readable when a future boundary provider prevents new generation.
- Collect the union of required support cells once across missing points. Compare persisted sites with existing neighboring recipes before adding any sites. Detect missing, conflicting or malformed dependencies. Keep bounded parallel inserts and unique-key winner selection. Validate the returned winner before using it.
- Preserve the full ordered support list inside each recipe. Reuse canonical values across edges, corners and overlaps. Retain successful inserts on partial failure. No write path for editing, deleting, republishing, or reseeding.
- Provide a specific, sanitized integrity error distinct from invalid input and connectivity failures. Never include driver details or connection settings in public responses.

**Exit checks** — repeated calls, opposite discovery directions, diagonal-only neighbors, multiple existing neighbors, contention, interrupted acquisition, and cold restart. Deliberate corruption must not silently regenerate a dependency.

## 3. Measure and validate the world

**Dependency** — milestones 1–2. **Deliverables** — read-only management queries and diagnostics.

- Aggregate total recipes, support-site count, generated footprint, placements, bounds, and first/latest discovery dates in MongoDB. Send compact totals. Keep expensive terrain inspection limited to the selected area.
- Validate integer center and radius (0–4) before I/O. Clip to the prototype coordinate limit. Distinguish in-bounds empty, unavailable, invalid, and generated areas.
- Check each visible stored recipe's format, world, stable identities, open-ground policy, asset references and support sites. Compare embedded sites against canonical storage. Report affected coordinates and actionable reasons without modifying anything.
- Compare each horizontal, vertical and diagonal pair once. Sample both ends and intermediate points on each edge and the common corner of diagonal neighbors. Compare every biome weight and elevation with a documented tolerance. Distinguish no comparable pairs from a successful comparison. Include the number of checked pairs, sample count and largest deviation.
- Publish JSON diagnostics that can be saved from the UI. Counts should describe their scope. Missing neighbors are undiscovered area, never an invitation to fill holes.

**Exit checks** — known small layouts have exact totals. Inject mismatches, missing sites and unsupported data in tests. Verify GET requests leave all three collections unchanged.

## 4. Build the interactive atlas

**Dependency** — milestone 3. **Deliverables** — navigable map, legend, status, explicit discovery, accessible controls.

- Keep /world linkable by center, zoom and layer. Provide 3×3 through 9×9 views, pan controls, direct coordinate entry, return to origin, and a clear north indicator. Allow panning by dragging as well as keyboard-accessible controls. Preserve navigation in browser history.
- Draw blended biome colors and a calibrated elevation view from the same evaluator used in diagnostics. Show locations of significant placements, the selected center, coordinates, and the 3×3 acquisition footprint. Make overlays switchable to inspect continuity. Bound preview resolution and avoid thousands of SVG elements.
- Display global statistics separately from visible coverage. Surface generation date and difficulty for inspected terrain. Link diagnostics to impacted quadrants. Provide a compact read-only inspector with a structured summary, terrain sample, placement identifiers, asset links, JSON, and navigation back to the atlas.
- Preview the exact missing coordinates and count for the center 3×3 at every zoom. Require explicit generation. Disable duplicate submissions and refresh after success or interruption. Avoid stale results on navigation. Never present a failed read as an empty world.
- Provide useful empty, fully acquired, inconsistent and disconnected states. Support desktop and narrow layouts with readable controls and a non-color indication of integrity problems.

**Exit checks** — exercise the built app in a browser on a temporary world, including navigation, both layers, generation, inspection and the switch from nine to three. Verify browsing issues no acquisition POST.

## 5. Verify the delivery and hand off

**Dependency** — milestones 1–4. **Deliverables** — runnable tests, operational instructions and recorded results.

- Run type checks, unit tests, production build, isolated Atlas tests, and built-server HTTP tests. Include a complete restart and compare exact snapshots. Check origin rejection, input limits and a clean offline error state. Use separate temporary databases with guarded cleanup. Never seed the developer's configured world during verification.
- Support an optional temporary demo for times when Atlas is unreachable. Use a separate loopback address, label the world as disposable and never switch an existing connection automatically.
- Document URLs, request and response contracts, local ports, validation math, interpretation of stats, asset revision procedure, troubleshooting, and recovery for interrupted or inconsistent worlds. Explain what should be backed up together. Update root and backend changelogs.
- Review the backend diff and shared changelog. Commit only the verified work, push to GitHub and confirm the remote branch.

**Exit checks** — report actual outcomes and limitations. A missing live database or failed browser test must be identified explicitly.

## Decisions outside this delivery

Player-level difficulty still needs an agreed bounding and simultaneous-discovery policy. Content authoring, blocking buildings and quest routes need gameplay definitions and review rules. Production hosting, accounts, community submissions and multiplayer remain outside the local prototype. The game owns local caches, saves, rendering, movement and offline enforcement. No server-side player records, continual synchronization, or personal timeline uploads are introduced.
