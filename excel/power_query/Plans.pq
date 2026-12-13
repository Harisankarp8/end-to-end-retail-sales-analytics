let
    Input = ReadCSV("outputs\sql\Q37.csv"),
    Selected = Table.SelectColumns(Input,{"payment_type", "payment_installments", "records", "paid"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"payment_type", type text},
        {"payment_installments", Int64.Type},
        {"records", Int64.Type},
        {"paid", Currency.Type}
    }, "en-US")
in
    Typed
