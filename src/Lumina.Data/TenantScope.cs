using Npgsql;

namespace Lumina.Data;

/// <summary>
/// Chapter 21: the tenant id for Chapter 17's row-level security, set once per
/// transaction. SET LOCAL takes no bind parameters, so set_config(..., true) is
/// the parameterized form with the same transaction scope.
/// </summary>
public static class TenantScope
{
    public static async Task SetAsync(
        NpgsqlConnection connection, NpgsqlTransaction tx, long customerId)
    {
        // First statement of every transaction, on the same connection and tx:
        await using (var tenant = new NpgsqlCommand(
            "SELECT set_config('app.customer_id', $1, true);", connection, tx))
        {
            tenant.Parameters.AddWithValue(customerId.ToString());
            await tenant.ExecuteNonQueryAsync();
        }
    }
}
