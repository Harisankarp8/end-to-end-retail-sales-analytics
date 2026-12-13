let
    Delivered = Table.SelectRows(Orders,each [Status]="delivered"),
    Summary = Table.Group(Delivered,{"State"},{
        {"Orders",each Table.RowCount(_),Int64.Type},
        {"Sales",each List.Sum([Sales]),Currency.Type},
        {"Known",each List.Count(List.Select([Timing],each List.Contains({"Early","On Time","Late"},_))),Int64.Type},
        {"Late",each List.Count(List.Select([Timing],each _="Late")),Int64.Type}
    }),
    Sorted = Table.Sort(Summary,{{"Sales",Order.Descending}})
in
    Sorted
