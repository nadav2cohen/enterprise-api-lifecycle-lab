using Orders.Api.Contracts.V1;

namespace Orders.Api.Validation;

/// <summary>Validates write requests and returns errors keyed by JSON property name (RFC 7807 "errors").</summary>
public static class OrderValidator
{
    public static readonly IReadOnlySet<string> SupportedCurrencies = new HashSet<string> { "USD", "EUR", "GBP", "ILS" };
    public const int MaxItems = 50;
    public const int MaxQuantity = 1000;
    public const decimal MaxUnitPrice = 1_000_000m;

    public static Dictionary<string, string[]> Validate(CreateOrderRequest request) =>
        ValidateCore(request.CustomerId, request.Items, request.Currency);

    public static Dictionary<string, string[]> Validate(UpdateOrderRequest request) =>
        ValidateCore(request.CustomerId, request.Items, request.Currency);

    private static Dictionary<string, string[]> ValidateCore(string? customerId, IReadOnlyList<OrderItem>? items, string? currency)
    {
        var errors = new Dictionary<string, List<string>>();
        void Add(string key, string message)
        {
            if (!errors.TryGetValue(key, out var list)) errors[key] = list = [];
            list.Add(message);
        }

        if (string.IsNullOrWhiteSpace(customerId))
            Add("customerId", "customerId is required.");
        else if (customerId.Length > 50)
            Add("customerId", "customerId must be 50 characters or fewer.");

        if (items is null || items.Count == 0)
            Add("items", "At least one item is required.");
        else if (items.Count > MaxItems)
            Add("items", $"No more than {MaxItems} items are allowed.");
        else
        {
            for (var i = 0; i < items.Count; i++)
            {
                var item = items[i];
                if (item is null) { Add($"items[{i}]", "Item must not be null."); continue; }
                if (string.IsNullOrWhiteSpace(item.Sku) || item.Sku.Length > 40)
                    Add($"items[{i}].sku", "sku is required and must be 40 characters or fewer.");
                if (item.Quantity is < 1 or > MaxQuantity)
                    Add($"items[{i}].quantity", $"quantity must be between 1 and {MaxQuantity}.");
                if (item.UnitPrice <= 0 || item.UnitPrice > MaxUnitPrice)
                    Add($"items[{i}].unitPrice", $"unitPrice must be greater than 0 and at most {MaxUnitPrice}.");
            }
        }

        if (currency is not null && !SupportedCurrencies.Contains(currency))
            Add("currency", $"currency must be one of: {string.Join(", ", SupportedCurrencies)}.");

        return errors.ToDictionary(kv => kv.Key, kv => kv.Value.ToArray());
    }
}
