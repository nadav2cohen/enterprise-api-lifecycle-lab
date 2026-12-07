using System.Text.Json.Serialization;
using Azure.Monitor.OpenTelemetry.AspNetCore;
using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Orders.Api.Data;
using Orders.Api.Endpoints;
using Orders.Api.Infrastructure;

var builder = WebApplication.CreateBuilder(args);

builder.Logging.ClearProviders();
if (builder.Environment.IsDevelopment())
{
    builder.Logging.AddSimpleConsole(o => { o.IncludeScopes = true; o.SingleLine = true; o.TimestampFormat = "HH:mm:ss "; });
}
else
{
    // Structured JSON logs to stdout (App Service log stream / container logs).
    builder.Logging.AddJsonConsole(o => { o.IncludeScopes = true; o.UseUtcTimestamp = true; o.TimestampFormat = "O"; });
}

builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<IOrderRepository>(sp => new InMemoryOrderRepository(sp.GetRequiredService<TimeProvider>()));
builder.Services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.Converters.Add(new JsonStringEnumConverter());
    // Strict numbers: reject "12" strings and document numeric fields as plain numbers in OpenAPI.
    o.SerializerOptions.NumberHandling = JsonNumberHandling.Strict;
});
builder.Services.AddProblemDetails(o => o.CustomizeProblemDetails = ctx =>
{
    var correlationId = ctx.HttpContext.GetCorrelationId();
    if (correlationId is not null) ctx.ProblemDetails.Extensions["correlationId"] = correlationId;
    ctx.ProblemDetails.Instance ??= ctx.HttpContext.Request.Path;
});
builder.Services.AddExceptionHandler<ProblemExceptionHandler>();
builder.Services.AddHealthChecks().AddCheck<OrderStoreHealthCheck>("order-store");
builder.Services.AddOrdersOpenApi();

// Application Insights via OpenTelemetry, only when a connection string is configured (App Service app setting).
if (!string.IsNullOrWhiteSpace(builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"]))
{
    builder.Services.AddOpenTelemetry().UseAzureMonitor();
}

var app = builder.Build();

app.UseMiddleware<CorrelationIdMiddleware>();
app.UseExceptionHandler();
app.UseStatusCodePages();

app.MapOpenApi("/openapi/{documentName}.json");
if (app.Configuration.GetValue("Features:SwaggerUi", true))
{
    app.UseSwaggerUI(o =>
    {
        o.RoutePrefix = "swagger";
        o.DocumentTitle = "Orders API — Swagger UI";
        o.SwaggerEndpoint("/openapi/v1.json", "Orders API v1");
        o.SwaggerEndpoint("/openapi/v2.json", "Orders API v2");
    });
    app.MapGet("/", () => Results.Redirect("/swagger")).ExcludeFromDescription();
}

app.MapHealthChecks("/health", new HealthCheckOptions { ResponseWriter = HealthResponseWriter.WriteAsync });
app.MapOrdersV1();
app.MapOrdersV2();

app.Run();

public partial class Program;
