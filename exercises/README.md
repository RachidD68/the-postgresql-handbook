# Exercise solutions

Three solutions per chapter — `basic`, `intermediate`, `challenge` — for all 23
chapters, matching Appendix D of the book. Chapters 1–20 and 23 are `.sql`;
Chapters 21 and 22 are `.cs`, because those chapters are C#.

Each file names the state it expects in its header:

```
-- Solution to Exercise 15.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 15
```

A solution that builds on work the chapter itself did (a table or column one
of its listings creates) names those files too, one `Setup:` line each, to be
run in order after the reset:

```
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 14
-- Setup:       sql/ch14/14-21-the-queue-table.sql
```

Five files hold no SQL to run. They are annotated notes for a paper or shell
exercise, and their `Run against:` line says so: `ch02/challenge`,
`ch18/basic`, `ch18/challenge`, `ch20/basic` and `ch20/intermediate`.

For every other `.sql` file, reset to that state first, run any `Setup:`
files, then run the file:

```
.\scripts\reset-to-chapter.ps1 -Chapter 15     # Windows
./scripts/reset-to-chapter.sh 15               # macOS / Linux

psql -d lumina -f exercises/ch15/solutions/intermediate.sql
```

## Some solutions fail on purpose

A few exercises ask you to prove that PostgreSQL *refuses* something — an
overflow, a constraint violation, a rolled-back transaction. Their solutions
contain statements that are supposed to raise an error, with the expected
SQLSTATE declared in an `expect-error` comment right above each one:

```
-- expect-error 23514
INSERT INTO attachment (ticket_id, filename, content_kind, byte_size, uploaded_at)
VALUES (1, 'empty.log', 'text/plain', 0, '2026-01-15 09:00:00+00');
```

| Solution | Deliberate error |
|---|---|
| `ch05/basic` | numeric overflow across the integer family |
| `ch05/challenge` | uncommitted enum value rejected |
| `ch06/basic` | named CHECK constraint violation |
| `ch06/intermediate` | exclusion constraint refusing an overlapping window |
| `ch14/basic` | `1/0` sabotage proving atomicity |
| `ch14/intermediate` | `lock_timeout` giving up with `55P03` (two connections, see below) |
| `ch17/basic` | two flavors of `42501` insufficient privilege |
| `ch17/intermediate` | `42501` once a reporting view is switched to `security_invoker` |
| `ch19/challenge` | `42830`: a foreign key that leaves out the partition key |

Run these under `psql` without `ON_ERROR_STOP=1` if you want to see every
statement execute; with it, psql stops at the first deliberate error, which is
also a fine way to read them one failure at a time. Either way, the error is the
answer — not a bug in the file.

`ch14/intermediate` needs two sessions, so it is marked the way Chapter 14's
own listings are: `-- [A]` and `-- [B]` comments say which session runs each
step, and `-- [B] expect-error 55P03` declares a step that must fail. Open two
`psql` windows and run the steps in file order, or let the runner do it:

```
python tools/run-two-conn.py exercises/ch14/solutions/intermediate.sql
```

## Running a C# solution

The six `.cs` files (Chapters 21 and 22) are classes with no entry point of
their own. To run one, copy it into the project it extends, `src/Lumina.Data`
for Chapter 21 or `src/Lumina.EfCore` for Chapter 22, add that project's
namespace at the top of the copy (`using Lumina.Data;` or
`using Lumina.EfCore;`), and call it from the project's `Program.cs`. After a
`-Chapter 21` reset, for example:

```
await TickedTicketsDemo.PrintTickedAsync(
    source, ["LUM-1003", "LUM-1005", "LUM-1008", "LUM-1013"]);     // 21.1
Console.WriteLine(await CreateTicketWithEventDemo.CreateAsync(source));  // 21.2
await NPlusOneCures.CompareAllThreeAsync(source);                  // 21.3
```

and after a `-Chapter 22` reset:

```
using var tagged = new TaggedDbContext();
TagQueryDemo.OneTicketsTags(tagged);   // 22.1
TranslationDrill.Run(db);              // 22.2
TicketWriteProof.Run();                // 22.3
```

The results Appendix D quotes came from these calls. 21.2 and 22.3 write, so
reset again afterwards.

## The harness

`tools/verify-exercises.ps1` checks every solution the way the listings are
checked:

```
.\tools\verify-exercises.ps1               # all 23 chapters
.\tools\verify-exercises.ps1 -Chapter 14   # one chapter
.\tools\verify-exercises.ps1 -SkipCs       # leave out the C# build
```

For each `.sql` solution it resets the database to the state in the
`Run against:` line, runs the `Setup:` files, then runs the solution through
psql and compares the errors raised with the errors declared. A solution passes
only when every `expect-error` statement fails with exactly that SQLSTATE and
nothing else fails. One marker covers one statement, and it sits in the comment
block directly above it. A two-connection solution runs through
`tools/run-two-conn.py`, which checks its declared steps. A file that is all comments (a paper or shell
exercise) is reported as notes only.

The C# solutions (Chapters 21 and 22) are compiled, not run:
`exercises/Exercises.csproj` builds them together with the sources of
`src/Lumina.Data` and `src/Lumina.EfCore`, the projects they extend, and the
harness reports each file's compile errors.

The script prints one line per solution and ends with
`exercises: N passed, M failed`; it exits non-zero if anything failed.
