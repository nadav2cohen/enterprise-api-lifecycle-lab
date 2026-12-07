using System.Diagnostics;
using System.Text.RegularExpressions;

namespace Orders.Api.Infrastructure;

/// <summary>
/// Propagates the x-correlation-id header (set by APIM or the caller), or creates one. The id is echoed on the
/// response, added to the logging scope and tagged on the current Activity (visible in Application Insights).
/// </summary>
public sealed partial class CorrelationIdMiddleware(RequestDelegate next, ILogger<CorrelationIdMiddleware> logger)
{
    public const string HeaderName = "x-correlation-id";
    public const string ItemKey = "CorrelationId";

    [GeneratedRegex("^[A-Za-z0-9._-]{1,64}$")]
    private static partial Regex AllowedPattern();

    public static string Resolve(string? incoming) =>
        !string.IsNullOrEmpty(incoming) && AllowedPattern().IsMatch(incoming) ? incoming : Guid.NewGuid().ToString("N");

    public async Task InvokeAsync(HttpContext context)
    {
        var correlationId = Resolve(context.Request.Headers[HeaderName].FirstOrDefault());
        context.Items[ItemKey] = correlationId;
        Activity.Current?.SetTag("correlation.id", correlationId);
        context.Response.OnStarting(() =>
        {
            context.Response.Headers[HeaderName] = correlationId;
            return Task.CompletedTask;
        });

        using (logger.BeginScope("CorrelationId:{CorrelationId}", correlationId))
        {
            await next(context);
        }
    }
}

public static class HttpContextCorrelationExtensions
{
    public static string? GetCorrelationId(this HttpContext context) =>
        context.Items.TryGetValue(CorrelationIdMiddleware.ItemKey, out var value) ? value as string : null;
}
