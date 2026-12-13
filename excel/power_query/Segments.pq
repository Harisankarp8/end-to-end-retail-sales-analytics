let
    Input = ReadCSV("outputs\sql\Q16.csv"),
    Selected = Table.SelectColumns(Input,{"segment", "buyers", "sales", "mean_recency_days"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"segment", type text},
        {"buyers", Int64.Type},
        {"sales", Currency.Type},
        {"mean_recency_days", type number}
    }, "en-US")
in
    Typed
