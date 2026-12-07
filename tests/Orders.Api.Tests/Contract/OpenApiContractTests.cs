using System.Text.Json.Nodes;
using Microsoft.AspNetCore.Mvc.Testing;
using YamlDotNet.Serialization;

namespace Orders.Api.Tests.Contract;

/// <summary>
/// Contract tests: the design-first OpenAPI documents in /openapi are the contract. The implementation's generated
/// OpenAPI must expose exactly the same operations (method + path + operationId), the same non-gateway response codes,
/// and the same property names in request/response schemas.
/// Design paths are relative to the APIM API (e.g. /orders); backend paths add the version prefix (/api/v1/orders).
/// </summary>
public class OpenApiContractTests(WebApplicationFactory<Program> factory) : IClassFixture<WebApplicationFactory<Program>>
{
    // Produced by APIM policies, not by the backend.
    private static readonly HashSet<string> GatewayOnlyStatusCodes = ["401", "403", "429"];
    private static readonly string[] Methods = ["get", "put", "post", "delete", "patch"];

    public static TheoryData<string> Versions => new() { "v1", "v2" };

    private static string RepoRoot()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (dir is not null && !File.Exists(Path.Combine(dir.FullName, "openapi", "orders-v1.yaml"))) dir = dir.Parent;
        return dir?.FullName ?? throw new InvalidOperationException("Repository root (openapi/orders-v1.yaml) not found.");
    }

    private static JsonObject LoadDesign(string version)
    {
        var yaml = File.ReadAllText(Path.Combine(RepoRoot(), "openapi", $"orders-{version}.yaml"));
        var graph = new DeserializerBuilder().Build().Deserialize<object>(yaml);
        var json = new SerializerBuilder().JsonCompatible().Build().Serialize(graph!);
        return JsonNode.Parse(json)!.AsObject();
    }

    private async Task<JsonObject> LoadImplementationAsync(string version) =>
        JsonNode.Parse(await factory.CreateClient().GetStringAsync($"/openapi/{version}.json"))!.AsObject();

    private static IEnumerable<(string Method, string Path, JsonObject Operation)> Operations(JsonObject doc, Func<string, string> mapPath) =>
        doc["paths"]!.AsObject().SelectMany(p => p.Value!.AsObject()
            .Where(m => Methods.Contains(m.Key))
            .Select(m => (m.Key, mapPath(p.Key), m.Value!.AsObject())));

    [Theory]
    [MemberData(nameof(Versions))]
    public async Task Operations_match_design(string version)
    {
        var design = Operations(LoadDesign(version), p => $"/api/{version}{p}").ToDictionary(o => $"{o.Method} {o.Path}");
        var impl = Operations(await LoadImplementationAsync(version), p => p).ToDictionary(o => $"{o.Method} {o.Path}");

        Assert.Equal(design.Keys.OrderBy(k => k), impl.Keys.OrderBy(k => k));
        foreach (var key in design.Keys)
            Assert.Equal(design[key].Operation["operationId"]!.ToString(), impl[key].Operation["operationId"]!.ToString());
    }

    [Theory]
    [MemberData(nameof(Versions))]
    public async Task Backend_response_codes_match_design(string version)
    {
        var design = Operations(LoadDesign(version), p => $"/api/{version}{p}").ToDictionary(o => $"{o.Method} {o.Path}");
        var impl = Operations(await LoadImplementationAsync(version), p => p).ToDictionary(o => $"{o.Method} {o.Path}");

        foreach (var (key, op) in design)
        {
            var expected = op.Operation["responses"]!.AsObject().Select(r => r.Key).Where(c => !GatewayOnlyStatusCodes.Contains(c)).Order();
            var actual = impl[key].Operation["responses"]!.AsObject().Select(r => r.Key).Order();
            Assert.True(expected.SequenceEqual(actual),
                $"{key}: design codes [{string.Join(",", expected)}] != implementation codes [{string.Join(",", actual)}]");
        }
    }

    [Theory]
    [MemberData(nameof(Versions))]
    public async Task Schemas_have_matching_property_names(string version)
    {
        var designDoc = LoadDesign(version);
        var implDoc = await LoadImplementationAsync(version);
        var design = Operations(designDoc, p => $"/api/{version}{p}").ToDictionary(o => $"{o.Method} {o.Path}");
        var impl = Operations(implDoc, p => p).ToDictionary(o => $"{o.Method} {o.Path}");

        foreach (var (key, op) in design)
        {
            var implOp = impl[key].Operation;
            CompareSchema($"{key} requestBody",
                op.Operation["requestBody"]?["content"]?["application/json"]?["schema"], designDoc,
                implOp["requestBody"]?["content"]?["application/json"]?["schema"], implDoc, depth: 0);

            foreach (var code in new[] { "200", "201" })
            {
                CompareSchema($"{key} {code}",
                    ResolveResponse(op.Operation["responses"]?[code], designDoc)?["content"]?["application/json"]?["schema"], designDoc,
                    implOp["responses"]?[code]?["content"]?["application/json"]?["schema"], implDoc, depth: 0);
            }
        }
    }

    private static JsonNode? ResolveResponse(JsonNode? response, JsonObject doc) =>
        response?["$ref"] is { } r ? doc["components"]!["responses"]![r.ToString().Split('/').Last()] : response;

    private static JsonNode? Resolve(JsonNode? schema, JsonObject doc)
    {
        while (schema?["$ref"] is { } r) schema = doc["components"]!["schemas"]![r.ToString().Split('/').Last()];
        return schema;
    }

    private static void CompareSchema(string context, JsonNode? design, JsonObject designDoc, JsonNode? impl, JsonObject implDoc, int depth)
    {
        design = Resolve(design, designDoc);
        impl = Resolve(impl, implDoc);
        if (design is null && impl is null) return;
        Assert.True(design is not null && impl is not null, $"{context}: schema present in only one document");
        if (depth > 4) return;

        if (design!["items"] is { } designItems)
        {
            CompareSchema($"{context}[]", designItems, designDoc, impl!["items"], implDoc, depth + 1);
            return;
        }

        if (design["properties"] is JsonObject designProps)
        {
            var implProps = impl!["properties"]?.AsObject() ?? [];
            var expected = designProps.Select(p => p.Key).Order().ToArray();
            var actual = implProps.Select(p => p.Key).Order().ToArray();
            Assert.True(expected.SequenceEqual(actual),
                $"{context}: design properties [{string.Join(",", expected)}] != implementation [{string.Join(",", actual)}]");
            foreach (var (name, propSchema) in designProps)
                CompareSchema($"{context}.{name}", propSchema, designDoc, implProps[name], implDoc, depth + 1);
        }
    }
}
