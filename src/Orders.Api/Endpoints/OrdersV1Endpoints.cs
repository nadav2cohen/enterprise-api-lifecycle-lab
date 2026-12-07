using Orders.Api.Contracts.V1;
using Orders.Api.Data;
using Orders.Api.Domain;
using Orders.Api.Infrastructure;
using Orders.Api.Validation;

namespace Orders.Api.Endpoints;

public static class OrdersV1Endpoints
{
    public const string BasePath = "/api/v1/orders";

    public static RouteGroupBuilder MapOrdersV1(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup(BasePath)
            .WithGroupName("v1")
            .WithTags("Orders")
            .ProducesProblem(StatusCodes.Status500InternalServerError);

        group.MapGet("", List)
            .WithOperationId("listOrders")
            .WithSummary("List orders")
            .WithDescription("Returns all orders, optionally filtered by status.")
            .Produces<IReadOnlyList<OrderResponse>>()
            .ProducesProblem(StatusCodes.Status400BadRequest);

        group.MapGet("{orderId:guid}", Get)
            .WithOperationId("getOrder")
            .WithSummary("Get an order")
            .WithDescription("Returns a single order by its identifier.")
            .Produces<OrderResponse>()
            .ProducesProblem(StatusCodes.Status404NotFound);

        group.MapPost("", Create)
            .WithOperationId("createOrder")
            .WithSummary("Create an order")
            .WithDescription("Creates a new order in Pending status.")
            .Accepts<CreateOrderRequest>("application/json")
            .Produces<OrderResponse>(StatusCodes.Status201Created)
            .ProducesValidationProblem();

        group.MapPut("{orderId:guid}", Update)
            .WithOperationId("updateOrder")
            .WithSummary("Replace an order")
            .WithDescription("Replaces the customer, items, currency and optionally the status of an existing order.")
            .Accepts<UpdateOrderRequest>("application/json")
            .Produces<OrderResponse>()
            .ProducesValidationProblem()
            .ProducesProblem(StatusCodes.Status404NotFound);

        group.MapDelete("{orderId:guid}", Delete)
            .WithOperationId("deleteOrder")
            .WithSummary("Delete an order")
            .WithDescription("Deletes an order.")
            .Produces(StatusCodes.Status204NoContent)
            .ProducesProblem(StatusCodes.Status404NotFound);

        return group;
    }

    internal static IResult NotFound(Guid orderId) =>
        Results.Problem(statusCode: StatusCodes.Status404NotFound, title: "Order not found",
            detail: $"Order '{orderId}' was not found.");

    private static IResult List(IOrderRepository repository, OrderStatus? status) =>
        Results.Ok(repository.List(status).Select(OrderResponse.From).ToList());

    private static IResult Get(Guid orderId, IOrderRepository repository) =>
        repository.Get(orderId) is { } order ? Results.Ok(OrderResponse.From(order)) : NotFound(orderId);

    private static IResult Create(CreateOrderRequest request, IOrderRepository repository, TimeProvider clock,
        ILoggerFactory loggerFactory)
    {
        var errors = OrderValidator.Validate(request);
        if (errors.Count > 0) return Results.ValidationProblem(errors);

        var order = repository.Add(new Order
        {
            Id = Guid.NewGuid(),
            CustomerId = request.CustomerId!,
            Currency = request.Currency ?? "USD",
            CreatedAt = clock.GetUtcNow(),
            Lines = request.Items!.Select(i => new OrderLine(i.Sku, i.Quantity, i.UnitPrice)).ToList()
        });

        loggerFactory.CreateLogger("Orders.Api.OrdersV1")
            .LogInformation("Order {OrderId} created for customer {CustomerId} with {ItemCount} items",
                order.Id, order.CustomerId, order.Lines.Count);

        return Results.Created($"{BasePath}/{order.Id}", OrderResponse.From(order));
    }

    private static IResult Update(Guid orderId, UpdateOrderRequest request, IOrderRepository repository,
        TimeProvider clock, ILoggerFactory loggerFactory)
    {
        var existing = repository.Get(orderId);
        if (existing is null) return NotFound(orderId);

        var errors = OrderValidator.Validate(request);
        if (errors.Count > 0) return Results.ValidationProblem(errors);

        var updated = new Order
        {
            Id = existing.Id,
            CreatedAt = existing.CreatedAt,
            CustomerId = request.CustomerId!,
            Currency = request.Currency ?? existing.Currency,
            Status = request.Status ?? existing.Status,
            Lines = request.Items!.Select(i => new OrderLine(i.Sku, i.Quantity, i.UnitPrice)).ToList(),
            UpdatedAt = clock.GetUtcNow()
        };
        if (!repository.Replace(updated)) return NotFound(orderId);

        loggerFactory.CreateLogger("Orders.Api.OrdersV1").LogInformation("Order {OrderId} updated", orderId);
        return Results.Ok(OrderResponse.From(updated));
    }

    private static IResult Delete(Guid orderId, IOrderRepository repository, ILoggerFactory loggerFactory)
    {
        if (!repository.Delete(orderId)) return NotFound(orderId);
        loggerFactory.CreateLogger("Orders.Api.OrdersV1").LogInformation("Order {OrderId} deleted", orderId);
        return Results.NoContent();
    }
}
