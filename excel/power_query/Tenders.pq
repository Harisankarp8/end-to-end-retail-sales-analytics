let
    Counts = Table.Group(Plans,{"payment_type"},{
        {"Multi",each List.Sum({0} & Table.SelectRows(_,each [payment_installments]>1)[records]),Int64.Type}
    }),
    Matched = Table.NestedJoin(Methods,{"payment_type"},Counts,{"payment_type"},"Usage",JoinKind.LeftOuter),
    Expanded = Table.ExpandTableColumn(Matched,"Usage",{"Multi"},{"Multi"})
in
    Expanded
