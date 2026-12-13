let
    Input = ReadCSV("outputs\sql\Q24.csv"),
    Selected = Table.SelectColumns(Input,{"customer_state", "customer_city", "orders", "sales"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"customer_state", type text},
        {"customer_city", type text},
        {"orders", Int64.Type},
        {"sales", Currency.Type}
    }, "en-US")
in
    Typed
