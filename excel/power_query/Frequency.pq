let
    Input = ReadCSV("outputs\excel_inputs\Frequency.csv"),
    Selected = Table.SelectColumns(Input,{"Frequency", "Buyers"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"Frequency", Int64.Type},
        {"Buyers", Int64.Type}
    }, "en-US")
in
    Typed
