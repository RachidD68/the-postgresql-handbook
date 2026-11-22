using Npgsql;

namespace Lumina.Data;

/// <summary>
/// Chapter 21: two driver features that remove round trips. One array parameter
/// stands in for a variable-length IN list, and an NpgsqlBatch sends several
/// statements in a single network crossing.
/// </summary>
public static class RoundTripDemo
{
    // One placeholder, one array value. The list can hold three ids or three
    // thousand; the SQL text never changes and no value is ever spliced into it.
    public static async Task<List<string>> ReferencesByIdAsync(
        NpgsqlDataSource source, long[] ids)
    {
        const string sql = """
            SELECT reference
            FROM ticket
            WHERE id = ANY($1)
            ORDER BY id;
            """;

        await using var command = source.CreateCommand(sql);
        command.Parameters.AddWithValue(ids);   // long[] travels as bigint[]

        var references = new List<string>();
        await using var reader = await command.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            references.Add(reader.GetString(0));
        return references;
    }

    // Two statements, one round trip. The reader walks the result sets in the
    // order the commands were added; NextResultAsync steps from one to the next.
    public static async Task TicketPageAsync(
        NpgsqlDataSource source, string reference)
    {
        await using var batch = source.CreateBatch();

        var header = new NpgsqlBatchCommand(
            "SELECT subject, status FROM ticket WHERE reference = $1;");
        header.Parameters.AddWithValue(reference);
        batch.BatchCommands.Add(header);

        var events = new NpgsqlBatchCommand(
            """
            SELECT e.event_kind, e.occurred_at
            FROM ticket_event AS e
            JOIN ticket AS t ON t.id = e.ticket_id
            WHERE t.reference = $1
            ORDER BY e.occurred_at, e.id;
            """);
        events.Parameters.AddWithValue(reference);
        batch.BatchCommands.Add(events);

        await using var reader = await batch.ExecuteReaderAsync();

        await reader.ReadAsync();
        var (subject, status) = (reader.GetString(0), reader.GetString(1));
        Console.WriteLine($"{reference}  {status}  {subject}");

        await reader.NextResultAsync();
        while (await reader.ReadAsync())
        {
            var occurredAt = reader.GetFieldValue<DateTimeOffset>(1);
            Console.WriteLine($"  {occurredAt:u}  {reader.GetString(0)}");
        }
    }

    public static async Task AnyAsync(NpgsqlDataSource source)
    {
        var references = await ReferencesByIdAsync(source, [3, 5, 8, 13]);
        Console.WriteLine(
            $"{references.Count} tickets: {string.Join(", ", references)}");
    }
}
