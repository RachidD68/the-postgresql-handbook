// Solution to Exercise 21.1 — The PostgreSQL Handbook, Appendix D.
// Run against: scripts/reset-to-chapter.ps1 -Chapter 21
// A method in the Lumina.Data idiom (src/Lumina.Data); compiled, with the
// other C# solutions, by exercises/Exercises.csproj.
// Run at chapter state 21: the four references below print four rows, LUM-1003 first.

using Npgsql;

public static class TickedTicketsDemo
{
    // The colleague's version, for the record. Never write it: each reference
    // is pasted into the SQL text, which is Listing 21.5's hole with a comma.
    //
    //   var sql = "SELECT reference, priority::text, subject FROM ticket " +
    //             "WHERE reference IN ('" + string.Join("','", references) + "')";

    public static async Task PrintTickedAsync(
        NpgsqlDataSource source, string[] references)
    {
        // One placeholder for the whole list. Two references or two hundred,
        // the SQL text is the same and no value is ever spliced into it.
        const string sql = """
            SELECT reference, priority::text, subject
            FROM ticket
            WHERE reference = ANY($1)
            ORDER BY reference;
            """;

        await using var command = source.CreateCommand(sql);
        command.Parameters.AddWithValue(references);   // string[] travels as text[]
        await using var reader = await command.ExecuteReaderAsync();

        while (await reader.ReadAsync())
        {
            var reference = reader.GetString(0);
            var priority = reader.GetString(1);
            var subject = reader.GetString(2);
            Console.WriteLine($"{reference}  {priority,-6}  {subject}");
        }
    }
}

// PrintTickedAsync(source, ["LUM-1003", "LUM-1005", "LUM-1008", "LUM-1013"])
// prints four rows. Add an attacker's string to the array, "') OR 1=1 --",
// and it still prints four: the string is compared with every reference as
// data and matches none. Pasted in by the colleague's string.Join, the same
// string closes the IN list and returns all 80,040 tickets. An empty array
// prints nothing and raises nothing, where an empty IN () is a syntax error.
