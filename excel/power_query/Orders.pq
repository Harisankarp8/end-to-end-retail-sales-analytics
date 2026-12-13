let
    Input = ReadCSV("outputs\excel_inputs\Orders.csv"),
    Selected = Table.SelectColumns(Input,{"Purchase", "State", "Status", "Amount", "Timing", "Days", "Score", "Freight"}),
    Typed = Table.TransformColumnTypes(Selected,{
        {"Purchase", type date},
        {"State", type text},
        {"Status", type text},
        {"Amount", Currency.Type},
        {"Timing", type text},
        {"Days", type number},
        {"Score", type number},
        {"Freight", Currency.Type}
    }, "en-US"),
    StateCodes = Table.TransformColumns(Typed,{{"State",each Text.Upper(Text.Trim(_)),type text}}),
    Completed = Table.AddColumn(StateCodes,"Sales",each if [Status]="delivered" then [Amount] else null,Currency.Type),
    MonthName = Table.AddColumn(Completed,"Mo",each Date.ToText([Purchase],"MMM","en-US"),type text),
    YearLabel = Table.AddColumn(MonthName,"Yr",each Text.From(Date.Year([Purchase])),type text)
in
    YearLabel
