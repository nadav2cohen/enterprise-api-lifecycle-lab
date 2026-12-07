using Orders.Api.Contracts.V1;
using Orders.Api.Validation;

namespace Orders.Api.Tests.Unit;

public class OrderValidatorTests
{
    private static CreateOrderRequest Valid() =>
        new("CUST-1001", [new OrderItem("SKU-A", 1, 10m)], "USD");

    [Fact]
    public void Valid_request_has_no_errors() => Assert.Empty(OrderValidator.Validate(Valid()));

    [Fact]
    public void Currency_is_optional() => Assert.Empty(OrderValidator.Validate(Valid() with { Currency = null }));

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void CustomerId_is_required(string? customerId)
    {
        var errors = OrderValidator.Validate(Valid() with { CustomerId = customerId });
        Assert.Contains("customerId", errors.Keys);
    }

    [Fact]
    public void CustomerId_longer_than_50_is_rejected()
    {
        var errors = OrderValidator.Validate(Valid() with { CustomerId = new string('C', 51) });
        Assert.Contains("customerId", errors.Keys);
    }

    [Fact]
    public void Items_are_required()
    {
        Assert.Contains("items", OrderValidator.Validate(Valid() with { Items = null }).Keys);
        Assert.Contains("items", OrderValidator.Validate(Valid() with { Items = [] }).Keys);
    }

    [Fact]
    public void Too_many_items_are_rejected()
    {
        var items = Enumerable.Range(0, OrderValidator.MaxItems + 1).Select(i => new OrderItem($"SKU-{i}", 1, 1m)).ToList();
        Assert.Contains("items", OrderValidator.Validate(Valid() with { Items = items }).Keys);
    }

    [Theory]
    [InlineData("", 1, 1, "items[0].sku")]
    [InlineData("SKU", 0, 1, "items[0].quantity")]
    [InlineData("SKU", 1001, 1, "items[0].quantity")]
    [InlineData("SKU", 1, 0, "items[0].unitPrice")]
    [InlineData("SKU", 1, -5, "items[0].unitPrice")]
    public void Invalid_item_fields_are_reported(string sku, int quantity, decimal price, string expectedKey)
    {
        var errors = OrderValidator.Validate(Valid() with { Items = [new OrderItem(sku, quantity, price)] });
        Assert.Contains(expectedKey, errors.Keys);
    }

    [Theory]
    [InlineData("XXX")]
    [InlineData("usd")]
    public void Unsupported_currency_is_rejected(string currency) =>
        Assert.Contains("currency", OrderValidator.Validate(Valid() with { Currency = currency }).Keys);

    [Fact]
    public void Update_request_uses_same_rules()
    {
        var errors = OrderValidator.Validate(new UpdateOrderRequest(null, null, "XXX", null));
        Assert.Equal(new[] { "currency", "customerId", "items" }, errors.Keys.OrderBy(k => k));
    }
}
