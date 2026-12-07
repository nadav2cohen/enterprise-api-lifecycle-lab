using System.ComponentModel;
using Orders.Api.Domain;

namespace Orders.Api.Contracts.V1;

[Description("A line item in an order.")]
public sealed record OrderItem(
    [property: Description("Stock keeping unit, e.g. SKU-KEYBOARD-01.")] string Sku,
    [property: Description("Quantity, 1–1000.")] int Quantity,
    [property: Description("Unit price, greater than 0.")] decimal UnitPrice);

[Description("An order (v1 representation).")]
public sealed record OrderResponse(
    Guid Id,
    string CustomerId,
    IReadOnlyList<OrderItem> Items,
    OrderStatus Status,
    decimal TotalAmount,
    string Currency,
    DateTimeOffset CreatedAt,
    DateTimeOffset? UpdatedAt)
{
    public static OrderResponse From(Order o) => new(
        o.Id, o.CustomerId,
        o.Lines.Select(l => new OrderItem(l.Sku, l.Quantity, l.UnitPrice)).ToList(),
        o.Status, o.TotalAmount, o.Currency, o.CreatedAt, o.UpdatedAt);
}

[Description("Request body for creating an order.")]
public sealed record CreateOrderRequest(
    [property: Description("Customer identifier, e.g. CUST-1001.")] string? CustomerId,
    [property: Description("One to 50 line items.")] IReadOnlyList<OrderItem>? Items,
    [property: Description("ISO 4217 currency code: USD, EUR, GBP or ILS. Defaults to USD.")] string? Currency);

[Description("Request body for replacing an order.")]
public sealed record UpdateOrderRequest(
    string? CustomerId,
    IReadOnlyList<OrderItem>? Items,
    string? Currency,
    [property: Description("New order status.")] OrderStatus? Status);
