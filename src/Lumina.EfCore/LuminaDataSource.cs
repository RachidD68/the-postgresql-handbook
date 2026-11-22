// One NpgsqlDataSource for the whole application (Chapter 21's rule, kept).
// EF Core is handed this instance instead of a connection string, so the raw
// lane and every DbContext draw from one pool and one set of type mappings.

using Npgsql;

namespace Lumina.EfCore;

public static class LuminaDataSource
{
    public static readonly NpgsqlDataSource Shared = Build();

    private static NpgsqlDataSource Build()
    {
        // Never a password in code: PGPASSWORD / pgpass.conf supply it,
        // exactly as they did for psql in Chapter 1.
        var dsn = Environment.GetEnvironmentVariable("LUMINA_DSN")
                  ?? "Host=localhost;Username=postgres;Database=lumina";
        var builder = new NpgsqlDataSourceBuilder(dsn);
        builder.MapEnum<TicketPriority>("lumina.ticket_priority");
        return builder.Build();
    }
}
