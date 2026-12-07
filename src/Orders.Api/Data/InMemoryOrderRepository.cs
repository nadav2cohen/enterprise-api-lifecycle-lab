using System.Collections.Concurrent;
using Orders.Api.Domain;

namespace Orders.Api.Data;

public interface IOrderRepository
{
    IReadOnlyList<Order> List(OrderStatus? status = null);
    Order? Get(Guid id);
    Order Add(Order order);
    bool Replace(Order order);
    bool Delete(Guid id);
    int Count { get; }
}

/// <summary>
/// Thread-safe in-memory store with deterministic seed data. Data is lost on restart and is not shared
/// between App Service instances — acceptable for the lab only.
/// </summary>
public sealed class InMemoryOrderRepository : IOrderRepository
{
    private readonly ConcurrentDictionary<Guid, Order> _orders = new();

    public static readonly Guid SeedOrder1 = Guid.Parse("3f1c2a9e-1b7d-4c55-9a0e-000000000001");
    public static readonly Guid SeedOrder2 = Guid.Parse("3f1c2a9e-1b7d-4c55-9a0e-000000000002");
    public static readonly Guid SeedOrder3 = Guid.Parse("3f1c2a9e-1b7d-4c55-9a0e-000000000003");

    public InMemoryOrderRepository(TimeProvider timeProvider, bool seed = true)
    {
        if (!seed) return;
        var now = timeProvider.GetUtcNow();
        Add(new Order
        {
            Id = SeedOrder1, CustomerId = "CUST-1001", Currency = "USD", Status = OrderStatus.Confirmed,
            CreatedAt = now.AddDays(-3),
            Lines = [new OrderLine("SKU-KEYBOARD-01", 2, 49.90m), new OrderLine("SKU-MOUSE-02", 1, 25.00m)]
        });
        Add(new Order
        {
            Id = SeedOrder2, CustomerId = "CUST-1002", Currency = "EUR", Status = OrderStatus.Shipped,
            CreatedAt = now.AddDays(-2),
            Lines = [new OrderLine("SKU-MONITOR-27", 1, 289.00m)]
        });
        Add(new Order
        {
            Id = SeedOrder3, CustomerId = "CUST-1001", Currency = "USD", Status = OrderStatus.Pending,
            CreatedAt = now.AddDays(-1),
            Lines = [new OrderLine("SKU-DOCK-USB-C", 1, 159.99m)]
        });
    }

    public int Count => _orders.Count;

    public IReadOnlyList<Order> List(OrderStatus? status = null) =>
        _orders.Values
            .Where(o => status is null || o.Status == status)
            .OrderBy(o => o.CreatedAt)
            .ThenBy(o => o.Id)
            .ToList();

    public Order? Get(Guid id) => _orders.TryGetValue(id, out var order) ? order : null;

    public Order Add(Order order)
    {
        if (!_orders.TryAdd(order.Id, order))
            throw new InvalidOperationException($"Order {order.Id} already exists.");
        return order;
    }

    public bool Replace(Order order)
    {
        if (!_orders.TryGetValue(order.Id, out var existing)) return false;
        return _orders.TryUpdate(order.Id, order, existing);
    }

    public bool Delete(Guid id) => _orders.TryRemove(id, out _);
}
