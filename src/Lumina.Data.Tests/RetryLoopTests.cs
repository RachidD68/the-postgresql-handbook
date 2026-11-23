using System.Data;
using Npgsql;
using Testcontainers.PostgreSql;
using Xunit;

namespace Lumina.Data.Tests;

/// <summary>
/// Chapter 21: proves that Listing 21.11's retry loop retries when the 40001
/// arrives at COMMIT, which is where SERIALIZABLE usually raises it. Two
/// transactions form Chapter 14's write skew: each reads what the other writes.
/// A deferred trigger parks the method under test inside its COMMIT until the
/// other transaction has committed first. Needs Docker.
/// </summary>
public sealed class RetryLoopTests : IAsyncLifetime
{
    private const string Image =
        "pgvector/pgvector:0.8.7-pg19" +
        "@sha256:89879f41d564f67b0c1462a491d16fcbc6de39ac10db17e7a4bba2138a5e0ba5";

    private const long Gate = 2111;   // advisory lock key, private to this test

    private readonly PostgreSqlContainer _postgres =
        new PostgreSqlBuilder(Image).WithDatabase("lumina").Build();

    private NpgsqlDataSource _source = null!;

    public async Task InitializeAsync()
    {
        await _postgres.StartAsync();
        _source = NpgsqlDataSource.Create(
            _postgres.GetConnectionString() + ";Search Path=lumina,public");

        foreach (var file in TicketLookupTests.SchemaFiles())
        {
            await using var migrate = _source.CreateCommand(
                await File.ReadAllTextAsync(file));
            await migrate.ExecuteNonQueryAsync();
        }

        // The ticket ResolveWithRefundAsync resolves, and the trigger that makes
        // its COMMIT wait for the advisory lock this test holds.
        await using var seed = _source.CreateCommand(
            $$"""
            INSERT INTO team (name, focus_area, created_at)
            VALUES ('Billing', 'billing', '2026-01-15 09:00:00+00');

            INSERT INTO customer (company_name, full_name, email, plan, signed_up_at)
            VALUES ('Acme', 'Ada Park', 'ada@acme.example', 'pro',
                    '2026-01-15 09:00:00+00');

            INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                                status, priority, channel, created_at)
            VALUES ('LUM-1031', 1, 1, 'Refund request', 'Body', 'open', 'normal',
                    'email', '2026-01-15 09:00:00+00');

            CREATE FUNCTION wait_at_commit() RETURNS trigger
            LANGUAGE plpgsql AS $fn$
            BEGIN
                PERFORM pg_advisory_xact_lock({{Gate}});
                RETURN NULL;
            END
            $fn$;

            CREATE CONSTRAINT TRIGGER wait_at_commit
                AFTER INSERT ON ticket_event
                DEFERRABLE INITIALLY DEFERRED
                FOR EACH ROW EXECUTE FUNCTION wait_at_commit();
            """);
        await seed.ExecuteNonQueryAsync();
    }

    [Fact]
    public async Task Retry_loop_retries_a_serialization_failure_raised_at_commit()
    {
        // Hold the gate, so the method under test will block inside COMMIT.
        await using var gate = await _source.OpenConnectionAsync();
        await ExecuteAsync(gate, null, $"SELECT pg_advisory_lock({Gate});");

        // The rival reads the refund events (which the method writes) ...
        await using var rivalConnection = await _source.OpenConnectionAsync();
        await using var rival =
            await rivalConnection.BeginTransactionAsync(IsolationLevel.Serializable);
        await ExecuteAsync(rivalConnection, rival,
            "SELECT count(*) FROM ticket_event WHERE event_kind = 'refund_issued';");

        // The method reports its attempt number on the console; capture it.
        var console = new StringWriter();
        Console.SetOut(console);

        var resolve = Task.Run(
            () => TransactionDemo.ResolveWithRefundAsync(_source));
        await WaitUntilBlockedInCommitAsync();

        // ... and writes a ticket (which the method read), then commits first.
        await ExecuteAsync(rivalConnection, rival,
            """
            INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                                status, priority, channel, created_at)
            VALUES ('LUM-1031A', 1, 1, 'Rival', 'Body', 'open', 'normal',
                    'email', '2026-01-15 09:00:00+00');
            """);
        await rival.CommitAsync();

        // Open the gate: the first COMMIT now fails with 40001, and the loop
        // must run the transaction again instead of throwing.
        await ExecuteAsync(gate, null, $"SELECT pg_advisory_unlock({Gate});");
        await resolve;

        await using var check = _source.CreateCommand(
            """
            SELECT t.status::text, count(e.id)
            FROM ticket AS t
            LEFT JOIN ticket_event AS e
                ON e.ticket_id = t.id AND e.event_kind = 'refund_issued'
            WHERE t.reference = 'LUM-1031'
            GROUP BY t.status;
            """);
        await using var reader = await check.ExecuteReaderAsync();
        Assert.True(await reader.ReadAsync());
        Assert.Equal("resolved", reader.GetString(0));
        Assert.Equal(1L, reader.GetInt64(1));
        Assert.Contains("Refund committed on attempt 2.", console.ToString());
    }

    public async Task DisposeAsync()
    {
        await _source.DisposeAsync();
        await _postgres.DisposeAsync();
    }

    private static async Task ExecuteAsync(
        NpgsqlConnection connection, NpgsqlTransaction? tx, string sql)
    {
        await using var command = new NpgsqlCommand(sql, connection, tx);
        await command.ExecuteNonQueryAsync();
    }

    private async Task WaitUntilBlockedInCommitAsync()
    {
        for (var i = 0; i < 300; i++)
        {
            await using var probe = _source.CreateCommand(
                """
                SELECT count(*) FROM pg_stat_activity
                WHERE wait_event_type = 'Lock' AND wait_event = 'advisory'
                  AND query ILIKE 'COMMIT%';
                """);
            if ((long)(await probe.ExecuteScalarAsync())! > 0) return;
            await Task.Delay(100);
        }
        throw new TimeoutException("The transaction never reached COMMIT.");
    }
}
