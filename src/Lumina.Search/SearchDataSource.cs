using Npgsql;
using Pgvector.Npgsql;

namespace Lumina.Search;

/// <summary>
/// Chapter 23's data source: the same LUMINA_DSN contract and the same
/// fallback as Chapter 21 (the book's container on its default port, 5432),
/// with one addition. UseVector() teaches Npgsql's type mapper that a
/// vector(n) column travels as Pgvector.Vector. No password lives in the
/// repository: Npgsql honors PGPASSWORD, libpq's own mechanism, and
/// production uses LUMINA_DSN. If you moved the container to another port
/// (Appendix A uses 5433 beside a native server), put that port in LUMINA_DSN.
/// </summary>
public static class SearchDataSource
{
    public static NpgsqlDataSource Create()
    {
        var dsn = Environment.GetEnvironmentVariable("LUMINA_DSN")
            ?? "Host=localhost;Username=postgres;Database=lumina";

        var builder = new NpgsqlDataSourceBuilder(dsn);
        builder.UseVector();   // vector(n) <-> Pgvector.Vector, both directions
        return builder.Build();
    }
}
