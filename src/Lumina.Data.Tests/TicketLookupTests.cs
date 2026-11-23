using Npgsql;
using Testcontainers.PostgreSql;
using Xunit;

namespace Lumina.Data.Tests;

/// <summary>
/// Chapter 21: an integration test against a real PostgreSQL. Testcontainers
/// starts a throwaway container from the image docker-compose.yml pins, the
/// test applies this repository's schema/ tree to it, and the query under test
/// runs on the same server version the application ships on. Needs Docker.
/// </summary>
public sealed class TicketLookupTests : IAsyncLifetime
{
    // The image docker-compose.yml pins, digest included.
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

        // The baseline, then every migration, in filename order.
        foreach (var file in SchemaFiles())
        {
            await using var migrate = _source.CreateCommand(
                await File.ReadAllTextAsync(file));
            await migrate.ExecuteNonQueryAsync();
        }
    }

    [Fact]
    public async Task Array_parameter_returns_only_the_tickets_asked_for()
    {
        await SeedFiveTicketsAsync();   // TEST-1 .. TEST-5, ids 1 to 5

        var found = await RoundTripDemo.ReferencesByIdAsync(_source, [2, 4, 99]);

        Assert.Equal(["TEST-2", "TEST-4"], found);
    }

    public async Task DisposeAsync()
    {
        await _source.DisposeAsync();
        await _postgres.DisposeAsync();
    }

    // A ticket needs a team and a customer: the foreign keys from Chapter 6 are
    // as real here as in production, which is the point of testing on PostgreSQL.
    private async Task SeedFiveTicketsAsync()
    {
        await using var seed = _source.CreateCommand(
            """
            INSERT INTO team (name, focus_area, created_at)
            VALUES ('Billing', 'billing', '2026-01-15 09:00:00+00');

            INSERT INTO customer (company_name, full_name, email, plan, signed_up_at)
            VALUES ('Acme', 'Ada Park', 'ada@acme.example', 'pro',
                    '2026-01-15 09:00:00+00');

            INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                                status, priority, channel, created_at)
            SELECT 'TEST-' || n, 1, 1, 'Subject ' || n, 'Body', 'open', 'normal',
                   'email', '2026-01-15 09:00:00+00'
            FROM generate_series(1, 5) AS n;
            """);
        await seed.ExecuteNonQueryAsync();
    }

    // schema/000-*.sql, 010-*.sql, then migrations/020-*.sql onward. The numeric
    // prefixes are unique across both folders, so the file name alone orders them.
    internal static IEnumerable<string> SchemaFiles()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null
            && !Directory.Exists(Path.Combine(dir.FullName, "schema")))
        {
            dir = dir.Parent;
        }
        if (dir is null)
            throw new DirectoryNotFoundException("schema/ not found above the test.");

        return Directory
            .EnumerateFiles(Path.Combine(dir.FullName, "schema"), "*.sql",
                SearchOption.AllDirectories)
            .OrderBy(Path.GetFileName, StringComparer.Ordinal);
    }
}
