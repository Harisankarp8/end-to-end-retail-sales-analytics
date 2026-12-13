let
    Input = ReadCSV("outputs\sql\Q36.csv"),
    Selected = Table.SelectColumns(Input,{"payment_type", "records", "paid"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"payment_type", type text},
        {"records", Int64.Type},
        {"paid", Currency.Type}
    }, "en-US")
in
    Typed
