let
    Input = ReadCSV("outputs\excel_inputs\Categories.csv"),
    Selected = Table.SelectColumns(Input,{"Category", "Items", "Orders", "Sales", "Freight"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"Category", type text},
        {"Items", Int64.Type},
        {"Orders", Int64.Type},
        {"Sales", Currency.Type},
        {"Freight", Currency.Type}
    }, "en-US")
in
    Typed
