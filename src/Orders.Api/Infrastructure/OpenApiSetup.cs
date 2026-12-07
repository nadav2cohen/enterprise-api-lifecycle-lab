using Microsoft.AspNetCore.OpenApi;
using Microsoft.OpenApi;

namespace Orders.Api.Infrastructure;

public static class OpenApiSetup
{
    public static readonly string[] Documents = ["v1", "v2"];

    public static IServiceCollection AddOrdersOpenApi(this IServiceCollection services)
    {
        foreach (var name in Documents)
        {
            services.AddOpenApi(name, options =>
            {
                // OpenAPI 3.0 maximizes compatibility with APIM import, Spectral rulesets and oasdiff.
                options.OpenApiVersion = OpenApiSpecVersion.OpenApi3_0;
                // Stable, version-independent operationIds (e.g. "getOrder" in both v1 and v2) without the
                // endpoint-name uniqueness constraint of WithName().
                options.AddOperationTransformer((operation, context, _) =>
                {
                    var id = context.Description.ActionDescriptor.EndpointMetadata.OfType<OperationIdMetadata>().LastOrDefault();
                    if (id is not null) operation.OperationId = id.OperationId;
                    return Task.CompletedTask;
                });
                options.AddSchemaTransformer((schema, context, _) =>
                {
                    if (context.JsonTypeInfo.Type.IsEnum) schema.Type = JsonSchemaType.String;
                    return Task.CompletedTask;
                });
                options.AddDocumentTransformer((document, _, _) =>
                {
                    document.Info = new OpenApiInfo
                    {
                        Title = "Orders API",
                        Version = name == "v1" ? "1.0.0" : "2.0.0",
                        Description = name == "v1"
                            ? "Sample Orders API (v1) for the Enterprise API Lifecycle lab. In-memory data; not for production."
                            : "Sample Orders API (v2): paged list and Money objects. Breaking changes versus v1.",
                        Contact = new OpenApiContact { Name = "Orders Platform Team (sample)", Email = "orders-team@example.com" },
                        License = new OpenApiLicense { Name = "MIT", Url = new Uri("https://opensource.org/licenses/MIT") }
                    };
                    return Task.CompletedTask;
                });
            });
        }
        return services;
    }
}

public sealed record OperationIdMetadata(string OperationId);

public static class OperationIdExtensions
{
    public static RouteHandlerBuilder WithOperationId(this RouteHandlerBuilder builder, string operationId) =>
        builder.WithMetadata(new OperationIdMetadata(operationId));
}
