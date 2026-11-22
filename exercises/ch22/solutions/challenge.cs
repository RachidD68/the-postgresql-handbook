// Solution to Exercise 22.3 — The PostgreSQL Handbook, Appendix D.
// Run against: scripts/reset-to-chapter.ps1 -Chapter 22
// Extends src/Lumina.EfCore; compiled by exercises/Exercises.csproj.

using Microsoft.EntityFrameworkCore;

public class TicketWriteService(LuminaDbContext db)
{
    // Guarded: the tracked write. EF's UPDATE carries the xmin token, so a
    // concurrent edit is detected, and survived once.
    public void SetSatisfaction(string reference, short score)
    {
        var ticket = db.Tickets.Single(t => t.Reference == reference);
        for (var attempt = 1; ; attempt++)
        {
            ticket.Satisfaction = score;
            try { db.SaveChanges(); return; }
            catch (DbUpdateConcurrencyException) when (attempt == 1)
            {
                db.Entry(ticket).Reload();   // take the winner's xmin
            }
        }
    }

    // Unguarded: one statement, nothing loaded, no token in the WHERE.
    public int SetSatisfactionBlind(string reference, short score) =>
        db.Tickets
            .Where(t => t.Reference == reference)
            .ExecuteUpdate(s => s.SetProperty(t => t.Satisfaction, (short?)score));
}

public static class TicketWriteProof
{
    // The proof, two contexts, as listing 22.19's demo staged it.
    public static void Run()
    {
        using var mine = new LuminaDbContext(logSql: true);
        using var theirs = new LuminaDbContext();
        var service = new TicketWriteService(mine);

        // Load the ticket into MY context first, so its xmin is on record...
        mine.Tickets.Single(t => t.Reference == "LUM-1001");

        // ...then let a rival write the row from another context.
        var rival = theirs.Tickets.Single(t => t.Reference == "LUM-1001");
        rival.Satisfaction = 2;
        theirs.SaveChanges();

        // Stale xmin: the first UPDATE matches zero rows, the retry wins.
        service.SetSatisfaction("LUM-1001", 5);

        // The blind write cannot lose, and cannot notice that it might have.
        Console.WriteLine($"{service.SetSatisfactionBlind("LUM-1001", 4)} row updated");
    }
}
