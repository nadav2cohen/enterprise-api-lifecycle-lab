using Orders.Api.Contracts.V2;
using Orders.Api.Data;
using Orders.Api.Domain;
using Orders.Api.Infrastructure;

namespace Orders.Api.Endpoints;

public static class OrdersV2Endpoints
{
    public const string BasePath = "/api/v2/orders";
    public const int DefaultPageSize = 20;
    public const int MaxPageSize = 100;

    public static RouteGroupBuilder MapOrdersV2(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup(BasePath)
            .WithGroupName("v2")
            .WithTags("Orders")
            .ProducesProblem(StatusCodes.Status500InternalServerError);

        group.MapGet("", List)
            .WithOperationId("listOrders")
            .WithSummary("List orders (paged)")
            .WithDescription("Returns a page of orders, optionally filtered by status.")
            .Produces<OrderPage>()
            .ProducesValidationProblem();

        group.MapGet("{orderId:guid}", Get)
            .WithOperationId("getOrder")
            .WithSummary("Get an order")
            .WithDescription("Returns a single order by its identifier.")
            .Produces<OrderResponse>()
            .ProducesProblem(StatusCodes.Status404NotFound);

        return group;
    }

    private static IResult List(IOrderRepository repository, OrderStatus? status, int? page, int? pageSize)
    {
        var p = page ?? 1;
        var size = pageSize ?? DefaultPageSize;
        var errors = new Dictionary<string, string[]>();
        if (p < 1) errors["page"] = ["page must be 1 or greater."];
        if (size is < 1 or > MaxPageSize) errors["pageSize"] = [$"pageSize must be between 1 and {MaxPageSize}."];
        if (errors.Count > 0) return Results.ValidationProblem(errors);

        var all = repository.List(status);
        var items = all.Skip((p - 1) * size).Take(size).Select(OrderResponse.From).ToList();
        return Results.Ok(new OrderPage(items, p, size, all.Count));
    }

    private static IResult Get(Guid orderId, IOrderRepository repository) =>
        repository.Get(orderId) is { } order ? Results.Ok(OrderResponse.From(order)) : OrdersV1Endpoints.NotFound(orderId);
}
