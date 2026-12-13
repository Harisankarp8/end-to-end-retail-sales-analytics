let
    Input = ReadCSV("outputs\excel_inputs\Sellers.csv"),
    Selected = Table.SelectColumns(Input,{"Seller", "Items", "Orders", "Sales", "rated_orders", "mean_score"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"Seller", type text},
        {"Items", Int64.Type},
        {"Orders", Int64.Type},
        {"Sales", Currency.Type},
        {"rated_orders", Int64.Type},
        {"mean_score", type number}
    }, "en-US")
in
    Typed
