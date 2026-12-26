using System.Data;
using Npgsql;

namespace Lumina.Data;

public static class TransactionDemo
{
    public static async Task ResolveWithRefundAsync(NpgsqlDataSource source)
    {
        const int maxAttempts = 3;

        for (var attempt = 1; attempt <= maxAttempts; attempt++)
        {
            await using var connection = await source.OpenConnectionAsync();
            await using var tx =
                await connection.BeginTransactionAsync(IsolationLevel.Serializable);
            try
            {
                // Both writes commit together or not at all — Chapter 14's
                // resolve-and-refund pair, now as application code. The guard is
                // on the refund itself: a ticket that already has a refund_issued
                // event matches nothing, whatever its status has become since.
                int resolved;
                await using (var resolve = new NpgsqlCommand(
                    """
                    UPDATE ticket AS t
                    SET status = 'resolved', resolved_at = '2026-01-15 09:20:00+00'
                    WHERE t.reference = $1
                      AND t.status IN ('open', 'waiting_on_customer')
                      AND NOT EXISTS (SELECT 1 FROM ticket_event AS e
                                      WHERE e.ticket_id = t.id
                                        AND e.event_kind = 'refund_issued');
                    """, connection, tx))
                {
                    resolve.Parameters.AddWithValue("LUM-1031");
                    resolved = await resolve.ExecuteNonQueryAsync();
                }

                if (resolved == 0)
                {
                    // Not open, already refunded, or no such ticket: the row count
                    // cannot say which, and none of the three is a refund to record.
                    await tx.RollbackAsync();
                    Console.WriteLine(
                        "No refund: not open, already refunded, or not found.");
                    return;
                }

                await using (var record = new NpgsqlCommand(
                    """
                    INSERT INTO ticket_event
                        (ticket_id, event_kind, payload, occurred_at)
                    SELECT id, 'refund_issued', '{"amount_cents": 4900}',
                           '2026-01-15 09:20:00+00'
                    FROM ticket WHERE reference = $1;
                    """, connection, tx))
                {
                    record.Parameters.AddWithValue("LUM-1031");
                    await record.ExecuteNonQueryAsync();
                }

                await tx.CommitAsync();
                Console.WriteLine($"Refund committed on attempt {attempt}.");
                return;
            }
            catch (PostgresException ex) when (ex.SqlState
                is PostgresErrorCodes.SerializationFailure   // 40001
                or PostgresErrorCodes.DeadlockDetected)      // 40P01
            {
                // Neither code is an error to log; each is a transaction to retry.
                // No RollbackAsync here: when COMMIT itself fails, the transaction
                // is already over. Disposing tx rolls back whatever is still open.
                if (attempt == maxAttempts) throw;
                await Task.Delay(50 * attempt);
            }
        }
    }
}
