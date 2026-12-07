namespace Orders.Api.Domain;

public enum OrderStatus
{
    Pending,
    Confirmed,
    Shipped,
    Cancelled
}

public sealed record OrderLine(string Sku, int Quantity, decimal UnitPrice);

/// <summary>Domain entity. Stored in memory only — suitable for the lab, not for production.</summary>
public sealed class Order
{
    public required Guid Id { get; init; }
    public required string CustomerId { get; set; }
    public required IReadOnlyList<OrderLine> Lines { get; set; }
    public OrderStatus Status { get; set; } = OrderStatus.Pending;
    public required string Currency { get; set; }
    public required DateTimeOffset CreatedAt { get; init; }
    public DateTimeOffset? UpdatedAt { get; set; }

    public decimal TotalAmount => Lines.Sum(l => l.Quantity * l.UnitPrice);
}
