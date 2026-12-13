(relativePath as text) as table =>
let
    Raw = Csv.Document(File.Contents(RootFolder & relativePath),
        [Delimiter=",",Encoding=65001,QuoteStyle=QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Raw,[PromoteAllScalars=true])
in
    Headers
