# Playdate AI Remote

Minimal Playdate prototype for controlling remote AI jobs from a handheld UI.

This project is not a real terminal emulator. It is a compact front-end for a
server that runs the actual AI tooling such as Claude Code, Codex, Gemini, or
your own agent workers.

## What it does

The current prototype can:

- show a list of jobs
- open job details
- display a short rolling log
- create a job from preset commands
- approve, retry, or cancel jobs that require confirmation

The networking layer is still fake on purpose. `Source/main.lua` includes a
local `Transport` table with mocked state transitions so the UI can be tested
before a backend exists.

## Why this shape

Playdate is a good fit for:

- dispatching predefined tasks
- checking job progress
- reviewing short logs
- sending approval decisions

Playdate is not a good fit for:

- full shell interaction
- long-form typing
- raw SSH terminal workflows

The practical architecture is:

```text
Playdate app -> HTTPS API -> your server -> AI runtime / agents
```

## Project layout

```text
Source/
  main.lua      # UI and fake transport
  pdxinfo       # Playdate metadata
README.md
```

## Run on Windows

1. Download and install the official Playdate SDK for Windows from
   [play.date/dev](https://play.date/dev/).
2. Open PowerShell and set the SDK path.
3. Compile the project with `pdc`.
4. Open the generated `.pdx` in Playdate Simulator.

Example:

```powershell
$env:PLAYDATE_SDK_PATH = "C:\PlaydateSDK"
$env:Path += ";C:\PlaydateSDK\bin"

cd W:\Projects\playdate-crank-ops
mkdir build -ErrorAction SilentlyContinue
pdc Source build\AIRemote.pdx
```

Then open `build\AIRemote.pdx` in the Simulator.

## Controls

- `Up / Down`: move selection
- `A`: open or confirm
- `B`: back
- `Right`: open compose screen from the list
- `Left / Right`: switch presets on the compose screen

## Suggested backend API

Keep Playdate as a thin client and run the real tools on your server.

Suggested endpoints:

- `POST /jobs`
- `GET /jobs`
- `GET /jobs/:id`
- `POST /jobs/:id/approve`
- `POST /jobs/:id/retry`
- `POST /jobs/:id/cancel`

Example response shape:

```json
{
  "id": 12,
  "title": "Fix failing tests",
  "status": "running",
  "requiresApproval": true,
  "log": [
    "Opened repository",
    "Ran unit tests",
    "Found 2 failing cases"
  ]
}
```

## Next steps

- replace the fake `Transport` with real HTTP calls
- add free-text task creation via Playdate keyboard
- persist recent jobs locally
- add pagination for longer logs
