// Solution to Exercise 22.2 — The PostgreSQL Handbook, Appendix D.
// Run against: scripts/reset-to-chapter.ps1 -Chapter 22
// Uses src/Lumina.EfCore; compiled by exercises/Exercises.csproj. Each
// original ran in psql at chapter state 22 and the LINQ translation's counts matched.

using Microsoft.EntityFrameworkCore;

public static class TranslationDrill
{
    public static void Run(LuminaDbContext db)
    {
        // Ch4: the NULL-aware filter — == null translates to IS NULL
        var silent = db.Tickets.Where(t => t.FirstResponseAt == null);
        // -> WHERE t.first_response_at IS NULL           862 rows, matches psql

        // Ch7: the ticket-with-customer join
        var joined = db.Tickets.Select(t => new { t.Reference, t.Customer.CompanyName });
        // -> INNER JOIN lumina.customer AS c ...         80,040 rows, matches

        // Ch8: per-team resolution average
        var averages = db.Tickets.Where(t => t.ResolutionMinutes != null)
            .GroupBy(t => t.TeamId)
            .Select(g => new { TeamId = g.Key,
                AvgMinutes = g.Average(t => t.ResolutionMinutes!.Value) });
        // -> GROUP BY t.team_id with avg(...)            2947.5 / 2706.2 / 2797.2

        // The proof the exercise asks for: the generated SQL, then the numbers.
        Console.WriteLine(silent.ToQueryString());
        Console.WriteLine(silent.Count());

        Console.WriteLine(joined.ToQueryString());
        Console.WriteLine(joined.Count());

        Console.WriteLine(averages.ToQueryString());
        foreach (var row in averages.OrderBy(a => a.TeamId))
            Console.WriteLine($"team {row.TeamId}: {row.AvgMinutes:F1}");
    }
}

// Notes on each translation.
//
// 1. == null is the safe spelling: EF translates it to IS NULL, sidestepping
//    the = NULL trap Chapter 4 set.
//
// 2. The join comes out INNER because customer_id is NOT NULL (Chapter 2's
//    NOT NULL steering the generator), as in Listing 22.6.
//
// 3. Average promises double, so the column is cast to float8 before avg;
//    Listing 22.7 showed the same type-minding with count(*)::int.
//
// Where the generated text differs cosmetically from the book's (parentheses,
// alias names), EXPLAIN both: the plans, not the spelling, decide equivalence.
