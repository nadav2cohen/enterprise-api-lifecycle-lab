using Orders.Api.Data;
using Orders.Api.Domain;
using Orders.Api.Infrastructure;

namespace Orders.Api.Tests.Unit;

public class InMemoryOrderRepositoryTests
{
    private static Order NewOrder(Guid? id = null) => new()
    {
        Id = id ?? Guid.NewGuid(), CustomerId = "CUST-9", Currency = "USD", CreatedAt = DateTimeOffset.UtcNow,
        Lines = [new OrderLine("SKU", 3, 2.5m)]
    };

    [Fact]
    public void Seeds_three_orders_by_default()
    {
        var repo = new InMemoryOrderRepository(TimeProvider.System);
        Assert.Equal(3, repo.Count);
        Assert.NotNull(repo.Get(InMemoryOrderRepository.SeedOrder1));
    }

    [Fact]
    public void Total_amount_is_sum_of_lines() => Assert.Equal(7.5m, NewOrder().TotalAmount);

    [Fact]
    public void Add_get_replace_delete_round_trip()
    {
        var repo = new InMemoryOrderRepository(TimeProvider.System, seed: false);
        var order = repo.Add(NewOrder());
        Assert.Same(order, repo.Get(order.Id));

        var replacement = NewOrder(order.Id);
        replacement.Status = OrderStatus.Shipped;
        Assert.True(repo.Replace(replacement));
        Assert.Equal(OrderStatus.Shipped, repo.Get(order.Id)!.Status);

        Assert.True(repo.Delete(order.Id));
        Assert.Null(repo.Get(order.Id));
        Assert.False(repo.Delete(order.Id));
    }

    [Fact]
    public void Replace_unknown_returns_false() =>
        Assert.False(new InMemoryOrderRepository(TimeProvider.System, seed: false).Replace(NewOrder()));

    [Fact]
    public void Duplicate_add_throws()
    {
        var repo = new InMemoryOrderRepository(TimeProvider.System, seed: false);
        var order = repo.Add(NewOrder());
        Assert.Throws<InvalidOperationException>(() => repo.Add(NewOrder(order.Id)));
    }

    [Fact]
    public void List_filters_by_status()
    {
        var repo = new InMemoryOrderRepository(TimeProvider.System);
        Assert.All(repo.List(OrderStatus.Pending), o => Assert.Equal(OrderStatus.Pending, o.Status));
        Assert.Single(repo.List(OrderStatus.Shipped));
    }
}

public class CorrelationIdTests
{
    [Theory]
    [InlineData("abc-123")]
    [InlineData("A.B_C-9")]
    public void Valid_incoming_id_is_kept(string id) => Assert.Equal(id, CorrelationIdMiddleware.Resolve(id));

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("has space")]
    [InlineData("<script>")]
    public void Invalid_or_missing_id_is_replaced(string? id)
    {
        var resolved = CorrelationIdMiddleware.Resolve(id);
        Assert.NotEqual(id, resolved);
        Assert.Equal(32, resolved.Length);
    }

    [Fact]
    public void Overlong_id_is_replaced() =>
        Assert.NotEqual(new string('a', 65), CorrelationIdMiddleware.Resolve(new string('a', 65)));
}
