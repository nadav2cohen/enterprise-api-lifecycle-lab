using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json.Nodes;
using Microsoft.AspNetCore.Mvc.Testing;
using Orders.Api.Data;

namespace Orders.Api.Tests.Integration;

/// <summary>In-process integration tests (TestServer). Mutating tests create their own orders.</summary>
public class OrdersV1ApiTests(WebApplicationFactory<Program> factory) : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly HttpClient _client = factory.CreateClient();
    private static readonly string Seed1 = InMemoryOrderRepository.SeedOrder1.ToString();

    private static StringContent Json(string json) => new(json, Encoding.UTF8, "application/json");

    private async Task<JsonNode> CreateOrderAsync()
    {
        var response = await _client.PostAsync("/api/v1/orders",
            Json("""{"customerId":"CUST-T1","items":[{"sku":"SKU-T","quantity":2,"unitPrice":10.25}],"currency":"EUR"}"""));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        return (await response.Content.ReadFromJsonAsync<JsonNode>())!;
    }

    [Fact]
    public async Task Health_returns_healthy()
    {
        var body = await _client.GetFromJsonAsync<JsonNode>("/health");
        Assert.Equal("Healthy", body!["status"]!.GetValue<string>());
    }

    [Fact]
    public async Task List_contains_seed_orders()
    {
        var list = (await _client.GetFromJsonAsync<JsonArray>("/api/v1/orders"))!;
        Assert.Contains(list, o => o!["id"]!.GetValue<string>() == Seed1);
    }

    [Fact]
    public async Task List_filter_by_invalid_status_returns_400() =>
        Assert.Equal(HttpStatusCode.BadRequest, (await _client.GetAsync("/api/v1/orders?status=Bogus")).StatusCode);

    [Fact]
    public async Task Get_seed_order_returns_expected_total()
    {
        var order = (await _client.GetFromJsonAsync<JsonNode>($"/api/v1/orders/{Seed1}"))!;
        Assert.Equal(124.80m, order["totalAmount"]!.GetValue<decimal>());
        Assert.Equal("Confirmed", order["status"]!.GetValue<string>());
    }

    [Fact]
    public async Task Get_unknown_order_returns_problem_details_with_correlation_id()
    {
        var response = await _client.GetAsync($"/api/v1/orders/{Guid.Empty}");
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
        var problem = (await response.Content.ReadFromJsonAsync<JsonNode>())!;
        Assert.Equal(404, problem["status"]!.GetValue<int>());
        Assert.Equal(response.Headers.GetValues("x-correlation-id").Single(), problem["correlationId"]!.GetValue<string>());
    }

    [Fact]
    public async Task Create_returns_201_with_location_that_resolves()
    {
        var response = await _client.PostAsync("/api/v1/orders",
            Json("""{"customerId":"CUST-T2","items":[{"sku":"SKU-T","quantity":1,"unitPrice":5}]}"""));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var created = (await response.Content.ReadFromJsonAsync<JsonNode>())!;
        Assert.Equal("Pending", created["status"]!.GetValue<string>());
        Assert.Equal("USD", created["currency"]!.GetValue<string>());

        var fetched = await _client.GetAsync(response.Headers.Location);
        Assert.Equal(HttpStatusCode.OK, fetched.StatusCode);
    }

    [Fact]
    public async Task Create_invalid_returns_validation_problem()
    {
        var response = await _client.PostAsync("/api/v1/orders", Json("""{"customerId":"","items":[],"currency":"XXX"}"""));
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var errors = (await response.Content.ReadFromJsonAsync<JsonNode>())!["errors"]!.AsObject();
        Assert.True(errors.ContainsKey("customerId"));
        Assert.True(errors.ContainsKey("items"));
        Assert.True(errors.ContainsKey("currency"));
    }

    [Theory]
    [InlineData("{bad json")]
    [InlineData("""{"customerId":"C","items":[{"sku":"S","quantity":"1","unitPrice":1}]}""")]
    [InlineData("[1,2,3]")]
    public async Task Malformed_body_returns_400(string body) =>
        Assert.Equal(HttpStatusCode.BadRequest, (await _client.PostAsync("/api/v1/orders", Json(body))).StatusCode);

    [Fact]
    public async Task Update_changes_status_and_sets_updatedAt()
    {
        var id = (await CreateOrderAsync())["id"]!.GetValue<string>();
        var response = await _client.PutAsync($"/api/v1/orders/{id}",
            Json("""{"customerId":"CUST-T1","items":[{"sku":"SKU-T","quantity":3,"unitPrice":1}],"status":"Shipped"}"""));
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var updated = (await response.Content.ReadFromJsonAsync<JsonNode>())!;
        Assert.Equal("Shipped", updated["status"]!.GetValue<string>());
        Assert.Equal("EUR", updated["currency"]!.GetValue<string>());
        Assert.NotNull(updated["updatedAt"]);
    }

    [Fact]
    public async Task Update_with_invalid_status_enum_returns_400()
    {
        var id = (await CreateOrderAsync())["id"]!.GetValue<string>();
        var response = await _client.PutAsync($"/api/v1/orders/{id}",
            Json("""{"customerId":"C","items":[{"sku":"S","quantity":1,"unitPrice":1}],"status":"Nope"}"""));
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    public async Task Update_unknown_returns_404() =>
        Assert.Equal(HttpStatusCode.NotFound, (await _client.PutAsync($"/api/v1/orders/{Guid.NewGuid()}",
            Json("""{"customerId":"C","items":[{"sku":"S","quantity":1,"unitPrice":1}]}"""))).StatusCode);

    [Fact]
    public async Task Delete_then_get_returns_404()
    {
        var id = (await CreateOrderAsync())["id"]!.GetValue<string>();
        Assert.Equal(HttpStatusCode.NoContent, (await _client.DeleteAsync($"/api/v1/orders/{id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _client.GetAsync($"/api/v1/orders/{id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await _client.DeleteAsync($"/api/v1/orders/{id}")).StatusCode);
    }

    [Fact]
    public async Task Correlation_id_is_echoed_when_valid()
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "/health");
        request.Headers.Add("x-correlation-id", "test-corr-1");
        var response = await _client.SendAsync(request);
        Assert.Equal("test-corr-1", response.Headers.GetValues("x-correlation-id").Single());
    }

    [Fact]
    public async Task Correlation_id_is_generated_when_invalid()
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "/health");
        request.Headers.TryAddWithoutValidation("x-correlation-id", "bad value!");
        var response = await _client.SendAsync(request);
        Assert.Matches("^[0-9a-f]{32}$", response.Headers.GetValues("x-correlation-id").Single());
    }

    [Theory]
    [InlineData("/openapi/v1.json")]
    [InlineData("/openapi/v2.json")]
    [InlineData("/swagger/index.html")]
    public async Task Documentation_endpoints_are_available(string path) =>
        Assert.Equal(HttpStatusCode.OK, (await _client.GetAsync(path)).StatusCode);
}

/// <summary>v2 tests use their own (unmutated) application instance.</summary>
public class OrdersV2ApiTests(WebApplicationFactory<Program> factory) : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly HttpClient _client = factory.CreateClient();

    [Fact]
    public async Task Paged_list_returns_envelope()
    {
        var page1 = (await _client.GetFromJsonAsync<JsonNode>("/api/v2/orders?page=1&pageSize=2"))!;
        Assert.Equal(2, page1["items"]!.AsArray().Count);
        Assert.Equal(3, page1["totalCount"]!.GetValue<int>());
        var page2 = (await _client.GetFromJsonAsync<JsonNode>("/api/v2/orders?page=2&pageSize=2"))!;
        Assert.Single(page2["items"]!.AsArray());
    }

    [Fact]
    public async Task V2_order_uses_money_and_customer_reference()
    {
        var order = (await _client.GetFromJsonAsync<JsonNode>($"/api/v2/orders/{InMemoryOrderRepository.SeedOrder1}"))!;
        Assert.Equal("CUST-1001", order["customer"]!["id"]!.GetValue<string>());
        Assert.Equal(124.80m, order["total"]!["amount"]!.GetValue<decimal>());
        Assert.Equal("USD", order["total"]!["currency"]!.GetValue<string>());
        Assert.Null(order["customerId"]);
    }

    [Theory]
    [InlineData("page=0")]
    [InlineData("pageSize=0")]
    [InlineData("pageSize=101")]
    public async Task Invalid_paging_returns_400(string query) =>
        Assert.Equal(HttpStatusCode.BadRequest, (await _client.GetAsync($"/api/v2/orders?{query}")).StatusCode);

    [Fact]
    public async Task V2_has_no_write_operations() =>
        Assert.Equal(HttpStatusCode.MethodNotAllowed,
            (await _client.PostAsync("/api/v2/orders", new StringContent("{}", Encoding.UTF8, "application/json"))).StatusCode);
}
