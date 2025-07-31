# Group Scholar Rec Letter Tracker

CLI for tracking scholarship recommendation letter requests, follow-ups, and due-date risk. Designed for Group Scholar ops teams to quickly log requests, prioritize reminders, and summarize status using a shared Postgres backend.

## Features
- Log recommendation requests with due dates, notes, and status.
- Record follow-ups and automatically move requests to pending.
- Flag upcoming due dates within a configurable window.
- Surface overdue requests with days overdue.
- Identify stale requests with no follow-up in a configurable window.
- View request detail and follow-up history in one command.
- Triage open requests with days remaining and follow-up counts.
- Summarize request counts by status.

## Tech
- Scheme (Chicken)
- PostgreSQL (production database)
- Shell wrapper for CLI

## Setup
1. Install Chicken Scheme (already installed via Homebrew in this environment):
   - `brew install chicken`
2. Ensure `psql` is available in your PATH.
3. Set a Postgres connection string in `GS_REC_DB_URL` or `DATABASE_URL`.

Example:
```
export GS_REC_DB_URL="postgresql://user:password@host:port/dbname"
```

## Database
Schema and seed data live in `db/schema.sql` and `db/seed.sql`.

## Usage
```
./bin/gs-rec-letter add --scholar "Avery Lin" --recommender "Dr. Priya Shah" --email "pshah@university.edu" --due 2026-03-01 --notes "STEM scholarship."
./bin/gs-rec-letter list
./bin/gs-rec-letter list --status requested
./bin/gs-rec-letter followup --id 2 --channel email --notes "Sent reminder with bullet points."
./bin/gs-rec-letter mark-received --id 4
./bin/gs-rec-letter due --days 10
./bin/gs-rec-letter overdue
./bin/gs-rec-letter stale --days 10
./bin/gs-rec-letter detail --id 2
./bin/gs-rec-letter triage
./bin/gs-rec-letter summary
```

## Testing
Unit tests validate argument parsing.
```
export GS_REC_NO_MAIN=1
csi -script tests/args_test.scm
```
