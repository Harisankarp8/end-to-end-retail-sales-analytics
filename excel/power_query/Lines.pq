let
    Input = ReadCSV("outputs\excel_inputs\Lines.csv"),
    Selected = Table.SelectColumns(Input,{"Status", "Lines"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"Status", type text},
        {"Lines", Int64.Type}
    }, "en-US")
in
    Typed
