// Solution to Exercise 22.1 — The PostgreSQL Handbook, Appendix D.
// Run against: scripts/reset-to-chapter.ps1 -Chapter 22
// Extends src/Lumina.EfCore without editing it: a context derived from
// LuminaDbContext adds Tag and the many-to-many, so the chapter's project
// stays exactly as printed. Compiled by exercises/Exercises.csproj.

using Microsoft.EntityFrameworkCore;

public class Tag
{
    public long Id { get; set; }
    public required string Name { get; set; }
    public required string Description { get; set; }

    public List<Ticket> Tickets { get; } = [];
}

public class TaggedDbContext : LuminaDbContext
{
    public DbSet<Tag> Tags => Set<Tag>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        // Before the base call: the base method ends with the snake_case
        // loop, and Tag's columns must be in the model when it runs.
        modelBuilder.Entity<Tag>(tag =>
        {
            tag.ToTable("tag");
            tag.HasMany(x => x.Tickets).WithMany()
                .UsingEntity("ticket_tag",
                    right => right.HasOne(typeof(Ticket)).WithMany()
                                  .HasForeignKey("ticket_id"),
                    left => left.HasOne(typeof(Tag)).WithMany()
                                .HasForeignKey("tag_id"));
        });
        base.OnModelCreating(modelBuilder);
    }
}

public static class TagQueryDemo
{
    public static void OneTicketsTags(TaggedDbContext db)
    {
        var tags = db.Tags
            .SelectMany(tag => tag.Tickets, (tag, ticket) => new { tag.Name, ticket.Reference })
            .Where(x => x.Reference == "LUM-1036")
            .OrderBy(x => x.Name)
            .Select(x => x.Name);

        Console.WriteLine(tags.ToQueryString());
        foreach (var name in tags) Console.WriteLine(name);
    }
}
