// =====================================================================
// DAY 6 | CR-1042 "the Allegro way" - ILLUSTRATIVE C#
//
// Allegro Horizon developers extend the platform with C#/.NET "class event"
// extensions (code that runs when a business object is saved/validated),
// customise screens through the Visual Model / Data Model, and report with SSRS
// on SQL Server.
//
// The Allegro SDK is licensed and its exact type names are NOT public, so the
// interfaces below (IClassEventContext, TradeRecord...) are PLACEHOLDERS that
// show the pattern. Map them to the SDK of your Allegro version.
// The lesson is the architecture: the SAME rules engine, a different thin adapter.
// =====================================================================
using System;
using System.Collections.Generic;
using System.Data.SqlClient;

namespace EtrmLab.Allegro.Cr1042
{
    // ---- placeholder shapes: replace with your Allegro SDK types ----
    public interface IClassEventContext
    {
        string UserName { get; }
        string ConnectionString { get; }
        void Fail(string userMessage);          // stop the save, show message
    }

    public sealed class TradeRecord
    {
        public int TradeId;
        public string Toolset;                  // e.g. "Physical Gas", "Futures"
        public int CounterpartyId;
        public string CounterpartyName;
        public string Broker;
        public decimal Quantity;
        public decimal Price;
        public string TargetStatus;
    }

    // ---- the extension: runs BEFORE the trade status change is committed ----
    public sealed class Cr1042TradeValidationExtension
    {
        private static readonly HashSet<string> Excluded = new HashSet<string> { "Futures" };

        public void OnBeforeStatusChange(IClassEventContext ctx, TradeRecord trade)
        {
            if (trade.TargetStatus != "Validated" || Excluded.Contains(trade.Toolset)) return;

            var failures = new List<string>();
            if (string.IsNullOrWhiteSpace(trade.Broker))
                failures.Add($"Trade {trade.TradeId}: Broker is mandatory for OTC trades.");

            decimal notional = Math.Abs(trade.Quantity * trade.Price);
            (decimal exposure, decimal? limit, decimal warnPct) = LoadCredit(ctx.ConnectionString, trade);

            if (limit == null)
                failures.Add($"No active credit limit for {trade.CounterpartyName}.");
            else if (exposure + notional > limit.Value)
                failures.Add($"Credit limit breach for {trade.CounterpartyName}: {exposure + notional:N0} > {limit.Value:N0}.");

            if (failures.Count > 0) ctx.Fail("CR-1042 blocked this validation:\n - " + string.Join("\n - ", failures));
        }

        // Parameterised SQL: SqlParameter, never string concatenation.
        private static (decimal, decimal?, decimal) LoadCredit(string cs, TradeRecord t)
        {
            using (var cn = new SqlConnection(cs))
            using (var cmd = new SqlCommand("dbo.usp_cr1042_party_exposure", cn))
            {
                cmd.CommandType = System.Data.CommandType.StoredProcedure;
                cmd.Parameters.AddWithValue("@party_id", t.CounterpartyId);
                cmd.Parameters.AddWithValue("@asof", DateTime.Today);
                cmd.Parameters.AddWithValue("@exclude_deal", t.TradeId);
                cn.Open();
                using (var r = cmd.ExecuteReader())
                {
                    r.Read();
                    decimal exposure = r.GetDecimal(r.GetOrdinal("exposure_usd"));
                    decimal? limit = r.IsDBNull(r.GetOrdinal("limit_usd")) ? (decimal?)null : r.GetDecimal(r.GetOrdinal("limit_usd"));
                    decimal warn = r.IsDBNull(r.GetOrdinal("warn_pct")) ? 90m : r.GetDecimal(r.GetOrdinal("warn_pct"));
                    return (exposure, limit, warn);
                }
            }
        }
    }
}
