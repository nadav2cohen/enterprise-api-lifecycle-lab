using System.ComponentModel;
using Orders.Api.Domain;

namespace Orders.Api.Contracts.V2;

[Description("Monetary amount with currency.")]
public sealed record Money(decimal Amount, string Currency);

[Description("Reference to the customer that placed the order.")]
public sealed record CustomerReference(string Id);

[Description("A line item in an order.")]
public sealed record OrderItem(string Sku, int Quantity, Money UnitPrice, Money LineTotal);

[Description("An order (v2 representation). Breaking change from v1: monetary values are Money objects and the customer is a reference object.")]
public sealed record OrderResponse(
    Guid Id,
    CustomerReference Customer,
    IReadOnlyList<OrderItem> Items,
    OrderStatus Status,
    Money Total,
    DateTimeOffset CreatedAt,
    DateTimeOffset? UpdatedAt)
{
    public static OrderResponse From(Order o) => new(
        o.Id,
        new CustomerReference(o.CustomerId),
        o.Lines.Select(l => new OrderItem(l.Sku, l.Quantity,
            new Money(l.UnitPrice, o.Currency), new Money(l.UnitPrice * l.Quantity, o.Currency))).ToList(),
        o.Status,
        new Money(o.TotalAmount, o.Currency),
        o.CreatedAt,
        o.UpdatedAt);
}

[Description("A page of orders. Breaking change from v1: the list operation returns a paged envelope instead of an array.")]
public sealed record OrderPage(IReadOnlyList<OrderResponse> Items, int Page, int PageSize, int TotalCount);
