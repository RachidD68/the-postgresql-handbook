using Npgsql;
using Testcontainers.PostgreSql;
using Xunit;

namespace Lumina.Data.Tests;

/// <summary>
/// Chapter 21: proves that Listing 21.11's guard is on the refund, not on the
/// status. A ticket that was refunded and has since been closed must not be
/// refunded again, and a ticket that is not open must not be refunded at all.
/// Needs Docker.
/// </summary>
public sealed class RefundGuardTests : IAsyncLifetime
{
    private const string Image =
        "pgvector/pgvector:0.8.7-pg19" +
        "@sha256:89879f41d564f67b0c1462a491d16fcbc6de39ac10db17e7a4bba2138a5e0ba5";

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

        await using var seed = _source.CreateCommand(
            """
            INSERT INTO team (name, focus_area, created_at)
            VALUES ('Billing', 'billing', '2026-01-15 09:00:00+00');

            INSERT INTO customer (company_name, full_name, email, plan, signed_up_at)
            VALUES ('Acme', 'Ada Park', 'ada@acme.example', 'pro',
                    '2026-01-15 09:00:00+00');
            """);
        await seed.ExecuteNonQueryAsync();
    }

    [Fact]
    public async Task A_refunded_then_closed_ticket_is_not_refunded_again()
    {
        // The starting point: LUM-1031 was refunded once and closed afterwards.
        await ExecuteAsync(
            """
            INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                                status, priority, channel, created_at,
                                resolved_at, closed_at)
            VALUES ('LUM-1031', 1, 1, 'Refund request', 'Body', 'closed', 'normal',
                    'email', '2026-01-15 09:00:00+00',
                    '2026-01-15 09:20:00+00', '2026-01-15 09:30:00+00');

            INSERT INTO ticket_event (ticket_id, event_kind, payload, occurred_at)
            SELECT id, 'refund_issued', '{"amount_cents": 4900}',
                   '2026-01-15 09:20:00+00'
            FROM ticket WHERE reference = 'LUM-1031';
            """);

        await TransactionDemo.ResolveWithRefundAsync(_source);

        Assert.Equal(("closed", 1L), await StatusAndRefundsAsync());
    }

    [Fact]
    public async Task Refund_close_rerun_reopen_rerun_records_one_refund()
    {
        await ExecuteAsync(
            """
            INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                                status, priority, channel, created_at)
            VALUES ('LUM-1031', 1, 1, 'Refund request', 'Body', 'open', 'normal',
                    'email', '2026-01-15 09:00:00+00');
            """);

        await TransactionDemo.ResolveWithRefundAsync(_source);
        Assert.Equal(("resolved", 1L), await StatusAndRefundsAsync());

        // Closed after the refund: the status alone no longer says "refunded".
        await ExecuteAsync(
            "UPDATE ticket SET status = 'closed' WHERE reference = 'LUM-1031';");
        await TransactionDemo.ResolveWithRefundAsync(_source);
        Assert.Equal(("closed", 1L), await StatusAndRefundsAsync());

        // Reopened: the status says "refund me", and the event still says no.
        await ExecuteAsync(
            "UPDATE ticket SET status = 'open' WHERE reference = 'LUM-1031';");
        await TransactionDemo.ResolveWithRefundAsync(_source);
        Assert.Equal(("open", 1L), await StatusAndRefundsAsync());
    }

    public async Task DisposeAsync()
    {
        await _source.DisposeAsync();
        await _postgres.DisposeAsync();
    }

    private async Task ExecuteAsync(string sql)
    {
        await using var command = _source.CreateCommand(sql);
        await command.ExecuteNonQueryAsync();
    }

    private async Task<(string Status, long Refunds)> StatusAndRefundsAsync()
    {
        await using var check = _source.CreateCommand(
            """
            SELECT t.status,
                   (SELECT count(*) FROM ticket_event AS e
                    WHERE e.ticket_id = t.id AND e.event_kind = 'refund_issued')
            FROM ticket AS t
            WHERE t.reference = 'LUM-1031';
            """);
        await using var reader = await check.ExecuteReaderAsync();
        Assert.True(await reader.ReadAsync());
        return (reader.GetString(0), reader.GetInt64(1));
    }
}
