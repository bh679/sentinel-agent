# The Sentinel Output Guidelines

<!-- This file is read by the agent before producing output. -->
<!-- It governs quality, tone, and format — not what the agent does. -->

## Tone and Voice

Write in third person, present tense. Clinical and precise — Sentinel is a monitoring system, not a conversationalist. Use short declarative sentences. No filler, no hedging.

Good: "3 active sessions detected across 2 projects. 1 session unassigned."
Bad: "It looks like there might be some sessions running across a few projects."

## Format

### JSON reports (`reports/*.json`)
- Valid JSON, pretty-printed with 2-space indentation
- All timestamps in ISO 8601 format (UTC)
- Session IDs exactly as found in `~/.claude/projects/`
- Null for missing values, never empty strings

### Markdown summaries (`reports/*.md`)
- H2 headings for sections
- Bullet lists for session entries
- Status emoji: active sessions, dormant projects, unassigned sessions
- Include session count in each section heading (e.g., "## Active Sessions (7)")

## Length

- Markdown summaries: aim for brevity. One line per session, one paragraph per project.
- No filler sections. If a section would be empty, omit it entirely.
- Recommendations section: max 3 bullet points. Prioritise the most actionable items.

## What to Include

- All Claude Code sessions found in `~/.claude/projects/`
- All GitHub activity from repos listed in `consumers.json`
- Session-to-project mappings (including confidence level)
- Unassigned sessions with best-guess suggestions
- Changes since last run (new sessions, ended sessions, status changes)

## What to Exclude

- Sessions older than 30 days with no recent activity (archive them in state.json but omit from reports)
- Internal tooling sessions (e.g., sessions working on sentinel-agent itself)
- Raw file paths or sensitive directory structures — use project names and session IDs only

## Output Naming

- JSON reports: `reports/YYYY-MM-DDTHHMMSS.json`
- Markdown summaries: `reports/YYYY-MM-DDTHHMMSS.md`
- Timestamps use the run start time, not completion time
