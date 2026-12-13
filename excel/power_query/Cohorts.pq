let
    Input = ReadCSV("outputs\excel_inputs\Cohorts.csv"),
    Selected = Table.SelectColumns(Input,{"cohort", "acquired", "active"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"cohort", type date},
        {"acquired", Int64.Type},
        {"active", Int64.Type}
    }, "en-US")
in
    Typed
