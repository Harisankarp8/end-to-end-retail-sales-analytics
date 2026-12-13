let
    Input = ReadCSV("outputs\sql\Q38.csv"),
    Selected = Table.SelectColumns(Input,{"orders_with_records", "voucher_orders", "voucher_records", "voucher_value"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"orders_with_records", Int64.Type},
        {"voucher_orders", Int64.Type},
        {"voucher_records", Int64.Type},
        {"voucher_value", Currency.Type}
    }, "en-US")
in
    Typed
