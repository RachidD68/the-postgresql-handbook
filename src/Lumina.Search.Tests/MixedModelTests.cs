using Npgsql;
using Pgvector;
using Pgvector.Npgsql;
using Testcontainers.PostgreSql;
using Xunit;

namespace Lumina.Search.Tests;

/// <summary>
/// Chapter 23's pair rule (embedding, embedding_model), under test: vectors from different embedding models
/// are not comparable, so a search must only ever rank rows embedded by the
/// query's own model. The trap is a table mid re-embed: a row stored by
/// another model can sit at distance zero from the query vector by accident,
/// and without the embedding_model predicate it would come back first.
/// Runs on the image docker-compose.yml pins. Needs Docker.
/// </summary>
public sealed class MixedModelTests : IAsyncLifetime
{
    private const string Image =
        "pgvector/pgvector:0.8.7-pg19" +
        "@sha256:89879f41d564f67b0c1462a491d16fcbc6de39ac10db17e7a4bba2138a5e0ba5";

    private const string QueryModel = "model-a";
    private const string OtherModel = "model-b";

    private readonly PostgreSqlContainer _postgres =
        new PostgreSqlBuilder(Image).WithDatabase("lumina").Build();

    private NpgsqlDataSource _source = null!;

    public async Task InitializeAsync()
    {
        await _postgres.StartAsync();

        // The baseline and every migration, so kb_article is exactly the
        // table Chapter 23 builds (vector(768), embedding_model, search_tsv).
        await using (var bootstrap = NpgsqlDataSource.Create(
            _postgres.GetConnectionString() + ";Search Path=lumina,public"))
        {
            foreach (var file in SchemaFiles())
            {
                await using var migrate = bootstrap.CreateCommand(
                    await File.ReadAllTextAsync(file));
                await migrate.ExecuteNonQueryAsync();
            }
        }

        // A fresh data source AFTER the migrations: UseVector() resolves the
        // vector type's OID when the first connection opens, and the extension
        // has to exist by then.
        var builder = new NpgsqlDataSourceBuilder(
            _postgres.GetConnectionString() + ";Search Path=lumina,public");
        builder.UseVector();
        _source = builder.Build();

        // Same title, same body, same vector - only the model differs. Ids
        // 1 and 2 by insertion order, so every tie breaks toward model-a.
        await InsertArticleAsync("Printer jams on feed", Axis(0), QueryModel);
        await InsertArticleAsync("Printer jams on feed", Axis(0), OtherModel);
        await InsertArticleAsync("Spooler stalls overnight", Axis(1), QueryModel);
    }

    [Fact]
    public async Task Semantic_search_ignores_rows_from_another_model()
    {
        var search = new KbSearch(_source, new StubEmbedder(QueryModel, Axis(0)));

        var hits = await search.SemanticAsync("printer", k: 5);

        // The model-b twin is at distance 0 too; it must not appear at all.
        Assert.Equal([1L, 3L], hits.Select(h => h.Id));
        Assert.Equal(0.0, hits[0].Score, precision: 6);
    }

    [Fact]
    public async Task Hybrid_search_lets_another_model_in_by_words_only()
    {
        var search = new KbSearch(_source, new StubEmbedder(QueryModel, Axis(0)));

        var hits = await search.HybridAsync("printer", k: 5);

        // Both twins match "printer" lexically (ranks 1 and 2). Only the
        // model-a twin is also in the vector lane, so the model-b twin scores
        // its lexical vote alone: 1/(60 + 2). Without the predicate it would
        // also collect a vector vote and score 2/62.
        var twin = Assert.Single(hits, h => h.Id == 2);
        Assert.Equal(1.0 / 62, twin.Score, precision: 9);
        Assert.Equal(1L, hits[0].Id);
    }

    public async Task DisposeAsync()
    {
        await _source.DisposeAsync();
        await _postgres.DisposeAsync();
    }

    // A unit vector along one axis of the 768-dimension space: cosine distance
    // is 0 to itself and 1 to any other axis, which keeps the expected
    // rankings obvious.
    private static Vector Axis(int i)
    {
        var values = new float[768];
        values[i] = 1f;
        return new Vector(values);
    }

    private async Task InsertArticleAsync(string title, Vector embedding, string model)
    {
        await using var insert = _source.CreateCommand(
            """
            INSERT INTO kb_article (title, body, embedding, embedding_model, created_at)
            VALUES ($1, 'Seen on the third floor.', $2, $3, '2026-01-15 09:00:00+00');
            """);
        insert.Parameters.AddWithValue(title);
        insert.Parameters.AddWithValue(embedding);
        insert.Parameters.AddWithValue(model);
        await insert.ExecuteNonQueryAsync();
    }

    private sealed class StubEmbedder(string modelName, Vector vector) : IEmbedder
    {
        public string ModelName => modelName;

        public Task<Vector> EmbedAsync(string text, CancellationToken ct = default)
            => Task.FromResult(vector);
    }

    // schema/000-*.sql, 010-*.sql, then migrations/020-*.sql onward, ordered by
    // file name (the numeric prefixes are unique across both folders).
    private static IEnumerable<string> SchemaFiles()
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
