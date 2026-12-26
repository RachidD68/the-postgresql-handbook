# The PostgreSQL Handbook

<p align="center">
  <img src="assets/cover-front.png" alt="The PostgreSQL Handbook — cover" width="420">
</p>

<p align="center"><strong>From First Query to Production Database</strong></p>

<p align="center"><em>From your first SELECT to indexes, query plans, row-level security, backups, partitioning, and replication — with the SQL listings run against a live PostgreSQL 19 by an automated harness.</em></p>

<p align="center"><strong>📖 <a href="https://leanpub.com/thepostgresqlhandbook">Read it on Leanpub</a></strong></p>

<p align="center"><sub>The book itself ships through Leanpub. This repository hosts the companion code, errata, and reader feedback.</sub></p>

> **Second edition.** This repository now tracks the second edition (v2), rebased on PostgreSQL 19. It supersedes v1, which targeted PostgreSQL 18.

---

## What's in this book

This book teaches **PostgreSQL** the way you will actually use it — through one running system, **Lumina Helpdesk**, a support-ticketing database that grows chapter by chapter from an empty schema into something with real constraints, real indexes, real roles, and a real logical replica.

Across five parts and twenty-three chapters you go from schema design and CRUD through relational thinking — joins, aggregation, subqueries and CTEs, window functions — into what makes PostgreSQL PostgreSQL: JSONB beside relational columns, full-text search, server-side functions and triggers, and MVCC concurrency explained without hand-waving. The back half is operations: indexes, EXPLAIN and query tuning, security and row-level security, backups and monitoring, partitioning, and streaming replication with connection pooling. The last three chapters connect it to application code — raw Npgsql, EF Core, and pgvector for semantic and hybrid search.

The book is 686 pages in its second edition: twenty-three chapters, seven appendices, 69 exercises with worked solutions, and 69 figures.

An automated harness ran 369 of the book's 378 SQL listings against a live PostgreSQL 19, each at the chapter state it assumes: a listing meant to succeed had to succeed, and a listing meant to fail had to fail with the error code the text names. The other nine are environment commands (creating a database, promoting a standby). The harness checks how each listing ends, not the rows it returns; most printed result grids are read in from captured runs rather than typed. The seed data is deterministic (a fixed random seed, a fixed timestamp anchor), so after a reset the grid you get should be the one in the book. All 69 exercise solutions go through the same harness.

## What's new in the second edition

- **PostgreSQL 19**, pgvector 0.8.7, .NET 10 and EF Core 10. One pgvector image, pinned by digest, serves every chapter.
- **Two new appendices:** F, upgrading and configuring a production server (pg_upgrade with `--check`, the settings that matter); G, PostgreSQL on RDS, Azure and Cloud SQL, and a CloudNativePG lab on a local kind cluster (`k8s/`).
- **Operations drills you can run:** point-in-time recovery (`tools/ch18-pitr-drill.ps1`), manual failover (`tools/ch20-failover-drill.ps1`), and a major-version upgrade (`tools/appf-upgrade-drill.ps1`), plus `replica` and `pooler` compose profiles for Chapter 20.
- **New material across the chapters:** upsert and MERGE, exclusion and deferrable constraints, percentiles, JSON_TABLE, tunable full-text search, function volatility, timeouts, generic plans, TLS and predefined roles, REPACK, and an expanded pgvector chapter (filtered search, halfvec, binary quantization, recall measured against exact search, hybrid search).
- **Corrections to first-edition advice,** including a C# retry loop that now retries a serialization failure raised at COMMIT (with a test), and row-level security that sets the tenant per transaction so it holds behind a connection pooler.

First-edition code is under the tag `v1.0`; this edition is `v2.0` and the `master` branch.

## Table of Contents

| # | Chapter | Part |
|---|---------|------|
| 1 | Why PostgreSQL, and Getting It Running | **I — Foundations** |
| 2 | Designing Lumina Helpdesk: Databases, Schemas, and Tables | I |
| 3 | CRUD: Inserting, Reading, Updating, Deleting | I |
| 4 | Filtering, Sorting, and Shaping Results | I |
| 5 | Data Types Done Right | I |
| 6 | Constraints: Making Bad Data Impossible | **II — Relational Thinking** |
| 7 | Joins: Reading Across Tables | II |
| 8 | Aggregation: From Rows to Answers | II |
| 9 | Subqueries and CTEs: Composing Queries | II |
| 10 | Window Functions: Analytics Without Leaving SQL | II |
| 11 | JSONB: Relational and Document, Together | **III — The PostgreSQL Difference** |
| 12 | Search: Pattern Matching and Full-Text | III |
| 13 | Server-Side Code: Views, Functions, Procedures, Triggers | III |
| 14 | Transactions and Concurrency: MVCC Without Tears | III |
| 15 | Indexes: The Right Tool for Each Shape of Question | **IV — Performance & Operations** |
| 16 | Reading the Planner's Mind: EXPLAIN and Query Tuning | IV |
| 17 | Security: Roles, Privileges, and Row-Level Security | IV |
| 18 | Backups, Maintenance, and Monitoring | IV |
| 19 | Partitioning: When One Table Isn't Enough | IV |
| 20 | Replication and Connection Pooling | IV |
| 21 | Talking to PostgreSQL from Code | **V — PostgreSQL in the Real World** |
| 22 | Gateway: PostgreSQL with EF Core | V |
| 23 | Gateway: PostgreSQL as an AI Database with pgvector | V |

Seven appendices follow: a native installation guide, a psql survival guide, the SQL style guide every listing obeys, worked solutions to all 69 exercises, a reference for what changed between PostgreSQL 17 and 19, a guide to upgrading and configuring a production server, and PostgreSQL on managed services and on Kubernetes. A page-numbered index closes the book.

---

## Companion code

### Target stack

- **PostgreSQL 19** (the book's output was captured on 19.0), via the provided Docker image or natively installed. The image is `pgvector/pgvector:0.8.7-pg19`, pinned by digest in `docker-compose.yml`:
  `pgvector/pgvector:0.8.7-pg19@sha256:89879f41d564f67b0c1462a491d16fcbc6de39ac10db17e7a4bba2138a5e0ba5`
- **.NET 10** / **C# 14** for the three companion projects behind Chapters 21–23 (Npgsql, EF Core, pgvector), plus Testcontainers test projects for Chapters 21 and 23
- `psql` for everything else — no ORM, no framework, until Chapter 21

> The first twenty chapters need nothing but PostgreSQL itself and a terminal. This is a SQL-first book: the C# in Chapters 21–23 connects the fluency you've already built to your application, it doesn't teach C#.

### Prerequisites

- **Docker** with Compose v2, or a native PostgreSQL 19 install (Appendix A)
- **git**, to clone this repository
- **.NET 10 SDK**, only for the `src/` projects behind Chapters 21–23
- **Python 3 with psycopg 3** (`pip install "psycopg[binary]"`), only if you run the verification harness on Chapter 14

### Quick start

macOS / Linux:

```bash
docker compose up -d
./scripts/reset-to-chapter.sh 1
```

Windows (PowerShell):

```powershell
docker compose up -d
.\scripts\reset-to-chapter.ps1 -Chapter 1
```

If PowerShell answers that running scripts is disabled on this system, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once, or call the script as `powershell -ExecutionPolicy Bypass -File .\scripts\reset-to-chapter.ps1 -Chapter 1`. If you downloaded the repository as a zip instead of cloning it, also run `Unblock-File .\scripts\*.ps1`.

If the shell answers `Permission denied` to the first form, run the script through bash instead: `bash scripts/reset-to-chapter.sh 1`.

That gives you the database Chapter 1 expects. Pass any chapter number to get the state that chapter opens from; each chapter's listings were verified against its own state. No Docker? Appendix A covers a native install; the scripts work identically against it, connecting via the standard `PGHOST` / `PGPORT` / `PGUSER` / `PGPASSWORD` environment variables (default `localhost:5432` as `postgres`). When a reset script finds no `psql` on your machine, it runs the one inside the `lumina-db` container, so Docker alone is enough.

To open psql in the container, connected to the book's database, and run any listing by the path the book prints:

```
docker exec -it lumina-db psql -U postgres -d lumina
\i sql/ch02/02-01-the-spreadsheet-smell.sql
```

The container sees `sql/` and `exercises/` read-only. If you created it before v2.1, run `docker compose up -d` once to add them; your data stays.

A reset drops and recreates the `lumina` and `lumina_replica` databases and the four roles Chapters 14 and 17 create (`lumina_api`, `lumina_app`, `lumina_readonly`, `support_agent`), and removes only the subscriptions and logical replication slots that belong to those databases. Use a server dedicated to the book: if the server holds any other database, the script stops and names it, and `-Force` (`--force` for the shell script) is how you tell it you meant that server.

What `docker compose up -d` starts:

- **PostgreSQL 19** (with pgvector 0.8.7) in the container `lumina-db`, published on `127.0.0.1:5432`. The superuser is `postgres` and the password is `lumina`. A `psql` on your own machine needs that password, so set `PGPASSWORD=lumina` or add a pgpass entry.
- **pgAdmin** (`dpage/pgadmin4:9`) at <http://localhost:8080>. Log in with `admin@example.com` / `lumina`. The server is already registered as **Lumina (lumina-db)** under the group *The PostgreSQL Handbook*; pgAdmin asks for the `postgres` password (`lumina`) the first time you open it.

Both ports are bound to the loopback interface, so nothing is reachable from another machine on your network. To change a port, a password, or the pgAdmin login, copy `.env.example` to `.env` and edit the values there.

**The data volume.** Since PostgreSQL 18, the images keep their data in a per-version directory under `/var/lib/postgresql`, so the compose file mounts the `lumina-data` volume there. A volume left over from the first edition still holds its PostgreSQL 18 cluster in that version's own directory; the 19 container does not read it and initializes a fresh cluster beside it. If you ran the first edition's compose file, start clean by removing the old volume once with `docker compose down -v`, then run `docker compose up -d` again. That deletes whatever the volume held, and the reset script rebuilds the database.

**A native server beside the container.** Every default in the book and this repository is the container on port 5432. Chapter 23 needs the pgvector-enabled image, which the compose file already uses for every chapter. If you also run a native PostgreSQL install on 5432, `docker compose up -d` collides with it. In that case give the container another port (Appendix A uses 5433) and point the scripts and the C# projects at it. `LUMINA_DSN` is needed because Npgsql does not read `PGPORT`:

macOS / Linux:

```bash
POSTGRES_PORT=5433 docker compose up -d
PGPORT=5433 PGPASSWORD=lumina ./scripts/reset-to-chapter.sh 23
export LUMINA_DSN="Host=localhost;Port=5433;Username=postgres;Database=lumina"
```

Windows (PowerShell):

```powershell
$env:POSTGRES_PORT = '5433'
docker compose up -d
$env:PGPORT     = '5433'
$env:PGPASSWORD = 'lumina'
.\scripts\reset-to-chapter.ps1 -Chapter 23
$env:LUMINA_DSN = 'Host=localhost;Port=5433;Username=postgres;Database=lumina'
```

(Or stop your native server and skip these overrides if you'd rather keep everything on 5432. Either works, just not both servers on the same port.)

### Clone

```bash
git clone https://github.com/RachidD68/the-postgresql-handbook.git
cd the-postgresql-handbook
```

### Run the verification harness

```powershell
.\tools\verify-listings.ps1 -Chapter 7
```

Runs every listing in Chapter 7 against a fresh `reset-to-chapter` state and checks how each one ends: a listing meant to run must exit cleanly, and a listing meant to fail must fail with the SQLSTATE the book names. This is the same harness every chapter was verified with before it shipped — 100% of non-skipped listings pass, and every listing meant to fail does so with its declared SQLSTATE. It does not compare the rows a query returns with the printed ones.

The harness does not compare result grids. The output the book prints was captured separately by `tools/capture-output.ps1` and is stored in `sql/chNN/.expected/`, one file per printed output, so you can check your own results against those files by eye or with `diff`.

It is also Windows-only for now. It is a PowerShell script that needs a `psql` on the host (unlike `reset-to-chapter`, it has no Docker fallback), and Chapter 14's two-connection listings additionally need `python` with psycopg 3. Those listings (`tools/run-two-conn.py`) open their own TCP connections from `PGHOST`, `PGPORT` and `PGPASSWORD` (default `localhost:5432`), whatever `psql` the harness uses, so point those variables at the server you reset before running Chapter 14. On macOS or Linux, reset with `reset-to-chapter.sh` and run the files in `sql/chNN/` through `psql` yourself.

### Run a companion project

```bash
dotnet build src/LuminaHelpdesk.slnx
dotnet run --project src/Lumina.Search        # Chapter 23: pgvector hybrid search
```

Chapter 21's demos run from their own folder. Change to `src/Lumina.Data`, set `PGPASSWORD` to the container's password (`lumina` unless you changed it), and run `dotnet run -- first-query`; every later Chapter 21 demo runs the same way. If the database is not on `localhost:5432`, put a full connection string, `Port` included, in `LUMINA_DSN`:

```bash
cd src/Lumina.Data
PGPASSWORD=lumina dotnet run -- first-query
# not on localhost:5432? e.g.
# LUMINA_DSN="Host=localhost;Port=5433;Username=postgres;Database=lumina" dotnet run -- first-query
```

### Repository layout

| Path | What it is |
|---|---|
| `docker-compose.yml` | PostgreSQL 19 (`pgvector/pgvector:0.8.7-pg19`, pinned by digest) + pgAdmin (`dpage/pgadmin4:9`), both published on `127.0.0.1` only — the Chapter 1 environment. Two opt-in profiles for Chapter 20: `replica` (a streaming standby) and `pooler` (PgBouncer) |
| `.env.example` | The compose defaults (ports, passwords, pgAdmin login). Copy to `.env` to override them |
| `schema/` | `010-core-schema.sql` (Chapter 2, frozen once shipped) plus additive migrations, one per schema-changing chapter |
| `seed/` | Deterministic data: `seed-core.sql` (the 40 tickets the book narrates), `seed-bulk.sql` (80k tickets for the performance chapters) |
| `sql/chNN/` | **Generated** — every listing printed in chapter NN, exactly as printed. Do not edit; they are emitted from the book's own source. `sql/chNN/.expected/` holds the captured output the book prints |
| `sql/manifests/` | **Generated** — the listing manifest per chapter, kept in sync with the book at render time |
| `exercises/chNN/solutions/` | Worked solutions (basic / intermediate / challenge) for all 69 exercises |
| `scripts/` | `reset-to-chapter.ps1 -Chapter N` (Windows) / `reset-to-chapter.sh N` (macOS/Linux) — rebuild the database to the state chapter N expects |
| `tools/` | The verification harness (`verify-listings.ps1`) and its companions — output capture (`capture-output.ps1`), output normalisation, and the two-connection runner Chapter 14 describes. Also the drills: `ch18-pitr-drill.ps1` (point-in-time recovery), `ch20-failover-drill.ps1` (manual failover) and `appf-upgrade-drill.ps1` (pg_upgrade 18 → 19, Appendix F) |
| `src/` | The C# solution for Chapters 21–23: `Lumina.Data` (Npgsql), `Lumina.EfCore` (EF Core), `Lumina.Search` (pgvector), `Lumina.Data.Tests` (Chapter 21 Testcontainers integration test) and `Lumina.Search.Tests` (Chapter 23 mixed-model search test; needs Docker) |
| `config/` | `book-settings.conf`, the planner settings the book's `EXPLAIN` output was captured under, and `pgadmin-servers.json`, which pre-registers the database in pgAdmin; `pgbouncer.ini` for the `pooler` profile (PgBouncer's user list is generated from `POSTGRES_PASSWORD` at start-up) |
| `k8s/` | Appendix G's CloudNativePG lab: a kind cluster, the pinned operator install, the Lumina `Cluster`, backups to an in-cluster object store, and a restore |

## Chapter state

Chapter state is a pure function of N: `reset-to-chapter.ps1 -Chapter N` (or `reset-to-chapter.sh N`) gives you the database as it stands when chapter N *opens* — the core schema (from Chapter 3 onward), every migration from earlier chapters, and the seeds N calls for, then `VACUUM (ANALYZE)`. The chapter's own DDL is yours to type as you follow along. If a listing from Chapter 9 misbehaves, reset to 9 — never assume state left over from other chapters.

## Determinism

Seeds use fixed ids, fixed timestamps (the book's "today" is `2026-01-15 09:00:00+00`), and prime-modulus arithmetic instead of `random()`, so after a reset your result grids should match the book's exactly. The reset script pins `jit = off` (already the default on PostgreSQL 19; the pin matters on 17 and 18), `work_mem`, and `random_page_cost` at the database level so your `EXPLAIN` output matches too, and sets `timezone = 'UTC'` there so timestamps print as they do in the book.

## Errata & feedback

Spotted a listing that won't run, output that doesn't match, or a claim that's out of date? Please [open an issue](../../issues/new). Reader corrections are how the book gets better.

## License

- The **companion code** in this repository is released under the [MIT License](./LICENSE) — use it, fork it, build on it freely, including in commercial work.
- The **book text** is © 2026, 2027 Rachid Dahir. Published by AviSoft. All rights reserved, and distributed via [Leanpub](https://leanpub.com/thepostgresqlhandbook).
