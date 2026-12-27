# world-war-time

A PC isometric RPG prototype with a shared, procedurally generated starting world and persistent local player timelines.

The server supplies immutable quadrant recipes, assets and boss definitions. Gameplay and player saves remain on the client.

## Project layout

- `backend/`: SvelteKit management application and world/content API. See its README for setup.
- [game/](game/README.md) contains the Godot client, controls, screenshots and playtesting instructions.
- `frontend/`: planned public website and content submissions.

See `AGENTS.md` for project requirements and architectural decisions.
