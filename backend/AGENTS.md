# Backend conventions

- Read the root AGENTS.md for shared world and client/server architecture.
- Follow the root Git workflow. After verification, automatically commit the task's changes with a `fix: `, `feat: `, or `refactor: ` message and push the current branch to GitHub via `origin`. Verify and report the result.
- Record completed backend changes in both `backend/CHANGELOG.md` and the root `CHANGELOG.md`, under `Unreleased` grouped by date. Preserve history. Keep the backend changelog limited to backend changes; the root changelog covers all affected components.
- This component uses SvelteKit 3, Svelte 5, TypeScript, and npm. Keep package-lock.json updated; do not introduce another package manager.
- Use MongoDB Atlas with Mongoose models. Keep connection code and models under src/lib/server/. Read credentials from private server environment variables; never expose or log the URI.
- Prefer available components imported from `sveltewind/components` over custom equivalents, including HTML primitives. Consult https://sveltewind.com and the installed package's types before using an API.
- Shared application components belong in `src/lib/components/`. Components unique to a page or route belong beside that page in `src/routes/`. Do not wrap library components without an application-specific reason.
- Keep Tailwind CSS 4 and Sveltewind palettes/source scanning in src/app.css. Initialize the Sveltewind theme in the root layout.
- Use SvelteKit 3's `#lib` imports and Svelte 5 runes. Keep database access out of browser modules.
- Management inspection must be read-only. Generation requires an explicit POST/action. Do not expose recipe edit/delete operations.
- Acquisition accepts only explicit missing coordinates (1–9); never expand a request into a full neighborhood. See docs/api.md, docs/acquire.schema.json and docs/acquire-response.schema.json for the Godot contract.
- Keep boundary sites immutable and retain their finite-support field interpretation across generator updates. New recipes must embed all sites that can influence their edges and corners.
- Never overwrite existing quadrant recipes. Coordinate identity and shared boundary constraints must be protected by persistence safeguards, not merely UI conventions.
- Keep `.env` untracked; `.env.example` documents configuration without credentials. The app must start without Atlas credentials and clearly describe unavailable database operations.

## Commands (run from backend/)

- `npm ci`: install the locked dependencies.
- `npm run dev -- --host 127.0.0.1 --port 5175 --strictPort` runs the local server at the game client’s development URL.
- `npm run demo` opens an isolated temporary world on loopback port 43128. Stop it before local or browser tests. Never point saved playthroughs at the temporary world.
- `npm run check`: Svelte and TypeScript checks.
- `npm test`: automated tests.
- `npm run test:local` runs the persistence, HTTP and browser suites with disposable local MongoDB after a production build. Chrome or Edge is required.
- `npm run test:browser` builds a separate browser test origin on port 43128 and exercises the atlas with a temporary database using .env credentials.
- `npm run test:integration`: Atlas tests using .env credentials and a randomly named temporary `wwt_test_*` database, removed afterward. Never run destructive tests against the configured gameplay database.
- `npm run test:http`: after building, exercise the real HTTP server and its restart persistence on loopback port 43127, using another isolated temporary database.
- `npm run build`: production build.
- `npm start`: run the Node build (loads .env).

Record actual verification and any unavailable Atlas integration checks in the handoff. Do not claim database persistence was tested using mocks alone.
