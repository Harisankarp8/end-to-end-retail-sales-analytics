param([ValidateSet("All","Import","Design","Verify")][string]$Phase="All")
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Set-Location $root
$cache=Join-Path $root '.runtime\stage7_sources.xlsx'
$file=Join-Path $root 'excel\retail_sales_dashboard.xlsx'
$log=Join-Path $root ".runtime\excel_$Phase.log"
$prefix='D:\RetailAnalyticsDev\venvs\retail-analytics\Scripts\python.exe'
if ($env:RETAIL_PYTHON) { $prefix=$env:RETAIL_PYTHON }
function Note($message) { Write-Output "$message" | Out-File $log -Append -Encoding utf8; Write-Host $message }
function TryStep($label,[scriptblock]$action){
    try{& $action; Note "OK $label"}catch{Note "UNVERIFIED $label $($_.Exception.Message) at $($_.InvocationInfo.ScriptLineNumber)"}
}
function Tab($name) {return $book.Worksheets.Item($name)}
function NewTab($name) {
    $sheet=$book.Worksheets.Add([Type]::Missing,$book.Worksheets.Item($book.Worksheets.Count))
    $sheet.Name=$name
    return $sheet
}
$pages=@("Executive Dashboard","Sales Analysis","Customer Analysis","Product Analysis","Regional Analysis","Seller Analysis","Logistics Analysis","Payment Analysis","KPI Validation","Documentation","Pivot Explorer")
$loads=[ordered]@{Orders=99441;Frequency=9;Categories=74;Lines=7;Sellers=2970;Cohorts=18;Segments=5;Cities=20;Plans=28;Vouchers=1;States=27;Tenders=5}
function ImportTables {
    $sheet=$book.Worksheets.Item(1)
    $sheet.Name=$pages[0]
    while ($book.Worksheets.Count -gt 1){$book.Worksheets.Item(2).Delete()}
    foreach($n in $pages[1..10]){$null=NewTab $n}
    $names=@('RootFolder','ReadCSV','Orders','Frequency','Categories','Lines','Sellers','Cohorts','Segments','Cities','Methods','Plans','Vouchers','States','Tenders')
    foreach($n in $names){
        $m=[IO.File]::ReadAllText("$root\excel\power_query\$n.pq").Replace('__ROOT__',"$root\")
        $null=$book.Queries.Add($n,$m)
    }
    foreach($n in $loads.Keys){
        $s=NewTab "Data $n"
        $x.ActiveWindow.DisplayGridlines=$false
        $link='OLEDB;Provider=Microsoft.Mashup.OleDb.1;Data Source=$Workbook$;Location='+$n+';Extended Properties=""'
        $lo=$s.ListObjects.Add(0,$link,$null,1,$s.Range('A1'))
        $lo.Name="t$n"
        $lo.TableStyle='TableStyleMedium2'
        $qt=$lo.QueryTable
        $qt.CommandType=2
        $qt.CommandText="SELECT * FROM [$n]"
        $qt.BackgroundQuery=$false
        $qt.RefreshOnFileOpen=$false
        $qt.AdjustColumnWidth=$false
        if(!$qt.Refresh($false)){throw "Unable to load $n"}
        $count=$lo.ListRows.Count
        Note "$n $count"
        if($count -ne $loads[$n]){throw "Row mismatch $n"}
        $s.UsedRange.Columns.ColumnWidth=17
        $s.Columns.Item(1).ColumnWidth=33
        $s.Rows.Item(1).RowHeight=25
        $x.ActiveWindow.SplitRow=1
        $x.ActiveWindow.FreezePanes=$true
        $s.Tab.Color=13816530
    }
    $s=Tab 'Documentation'
    TryStep 'Formula' {$s.Range('A1').Formula='=IF(1=1,2,0)';Note $s.Range('A1').Text}
    TryStep 'XLOOKUP' {$s.Range('A2').Formula='=_xlfn.XLOOKUP(1,tFrequency[Frequency],tFrequency[Buyers])'; Note $s.Range('A2').Text}
    TryStep 'Dynamic array' {$s.Range('A3').Formula='=_xlfn.UNIQUE(tFrequency[Frequency])';Note $s.Range('A3').Text}
    $s.Range('A1:A15').ClearContents() | Out-Null
    (Tab $pages[0]).Activate()
    $book.SaveAs($cache,51)
    Note 'Query cache saved'
}

function ColorCode($hex){return [Drawing.ColorTranslator]::ToOle([Drawing.ColorTranslator]::FromHtml("#$hex"))}
$navy=ColorCode '16324F';$teal=ColorCode '008C95';$blue=ColorCode '3478B8'
$light=ColorCode 'F2F4F7';$white=16777215;$orange=ColorCode 'E69F00';$soft=ColorCode 'DFF2F2';$muted=ColorCode '475F76'
$brl='"R$" #,##0.00;[Red]("R$" #,##0.00);"-"'
$int='#,##0';$pct='0.00%;[Red](0.00%);0.00%';$dec='0.00'
function Block($s,$addr,$value,$background,$ink,$size=11,$bold=$true,$align=-4131){
    $r=$s.Range($addr)
    if($r.Count -gt 1){$r.Merge()}
    $r.Interior.Color=$background
    $r.Font.Color=$ink
    $r.Font.Size=$size
    $r.Font.Bold=$bold
    $r.HorizontalAlignment=[int]$align
    $r.ShrinkToFit=$true
    if($align -eq -4131){$r.IndentLevel=1}
    $cell=$r.Cells.Item(1,1)
    if("$value".StartsWith('=')){$cell.Formula=$value}else{$cell.Value2=$value}
}
function Base($s,$num,$title,$subtitle,$last=40){
    $s.Activate()
    $x.ActiveWindow.DisplayGridlines=$false
    $x.ActiveWindow.Zoom=80
    $s.Tab.Color=if($num -eq 1){$orange}elseif($num -le 8){$teal}else{$blue}
    $r=$s.Range("A1:L$last")
    $r.Font.Name="Calibri";$r.Font.Size=11;$r.Font.Color=$navy
    $r.VerticalAlignment=-4108;$r.ColumnWidth=13.8;$r.RowHeight=21
    $r.Interior.Color=$light
    Block $s 'A1:I1' "OLIST     /     BRAZIL     +     RETAIL ANALYTICS                                      HARISANKAR P" $navy $white 10
    Block $s 'J1:L1' ('STAGE 07      /      {0:00}   OF   11' -f $num) $teal $white 10 $true -4108
    Block $s 'A2:L2' $title $navy $white 21
    $s.Rows.Item(2).RowHeight=36
    Block $s 'A3:L3' $subtitle $white $muted 11 $false
    $s.Rows.Item(3).RowHeight=25
    $s.Rows.Item(4).RowHeight=8
    $x.ActiveWindow.SplitRow=3;$x.ActiveWindow.FreezePanes=$true
}
function Band($s,$range,$label){Block $s $range $label $teal $white 11}
function Caption($s,$range,$label){Block $s $range $label $soft $navy 10 $false}
function Grid($s,$row,$start,$labels,$len){
    $labs=$labels.Split('|')
    $r=$s.Cells.Item($row,$start).Resize(1,$labs.Count)
    $r.Interior.Color=$navy;$r.Font.Color=$white;$r.Font.Bold=$true
    $r.Font.Size=10;$r.ShrinkToFit=$true;$r.HorizontalAlignment=-4108
    $s.Rows.Item($row).RowHeight=24
    for($j=0;$j -lt $labs.Count;$j++){$r.Cells.Item(1,($j+1)).Value2=$labs[$j]}
    $d=$r.Offset(1,0).Resize($len,$labs.Count)
    $d.Interior.Color=$white;$d.ShrinkToFit=$true
    $d.HorizontalAlignment=-4108
    $d.Borders.Item(12).Color=$light
}
function Fill($s,$col,$from,$to,$formula,$format='General'){
    $r=$s.Range("$col$from"+":"+"$col$to")
    $r.Cells.Item(1,1).Formula=$formula
    if($to -gt $from){$null=$r.FillDown()}
    $r.NumberFormat=$format
}
function Pull($s,$col,$first,$last,$field,$format='General'){
    Fill $s $col $first $last ('=INDEX('+ $field +',ROWS($A$'+$first+':A'+$first+'))') $format
}
function DataBar($s,$addr){
    $bar=$s.Range($addr).FormatConditions.AddDatabar()
    $bar.BarColor.Color=ColorCode 'A5DEDA'
    $bar.MinPoint.Modify(0,0)
}
function Tile($s,$cols,$row,$label,$formula,$format,$ink=$navy){
    $a,$b=$cols.Split(':')
    Block $s ("$a$row"+":"+"$b$row") $label $white $muted 10 $true -4108
    $row++
    $addr="$a$row"+":"+"$b$row"
    Block $s $addr $formula $white $ink 18 $true -4108
    $s.Range($addr).NumberFormat=$format
    $s.Rows.Item($row).RowHeight=29
}
function ListChoice($s,$addr,$source,$value){
    $r=$s.Range($addr)
    $r.Validation.Add(3,1,1,$source)
    $r.Validation.InCellDropdown=$true
    $r.Interior.Color=ColorCode 'FFF1CC';$r.Font.Color=$navy;$r.Font.Bold=$true
    $r.ShrinkToFit=$true;$r.HorizontalAlignment=-4108
    $r.Value2=$value
}
function Reports {
    $s=Tab 'Sales Analysis'
    Base $s 2 'Sales and growth' 'Delivered orders by purchase month   /   Growth uses January 2017 through July 2018 only. A dash in the comparison columns means no valid baseline.' 48
    Band $s 'A5:F5' '01    Monthly trading'
    Band $s 'G5:L5' '02    Quarterly performance'
    Grid $s 6 1 'Month|Sales (BRL)|Orders|AOV|MoM|YoY' 23
    Grid $s 6 7 'Quarter|Sales (BRL)|Orders|AOV|Start|Window' 9
    $months=Import-Csv outputs/sql/Q06.csv
    for($i=0;$i -lt $months.Count;$i++){$s.Cells.Item(($i+7),1).Formula=[string][datetime]::Parse($months[$i].month_start).ToOADate()}
    $s.Range('A7:A29').NumberFormat='mmm yyyy'
    Fill $s B 7 29 '=SUMIFS(tOrders[Sales],tOrders[Purchase],">="&A7,tOrders[Purchase],"<"&EDATE(A7,1))' $brl
    Fill $s C 7 29 '=COUNTIFS(tOrders[Status],"delivered",tOrders[Purchase],">="&A7,tOrders[Purchase],"<"&EDATE(A7,1))' $int
    Fill $s D 7 29 '=IFERROR(B7/C7,"")' $brl
    $s.Range('E7:F29').Value2='-'
    Fill $s E 11 28 '=IFERROR(B11/B10-1,"")' $pct
    Fill $s F 22 28 '=IFERROR(B22/B10-1,"")' $pct
    $s.Range('A7:A9').Interior.Color=ColorCode 'FFEAC0';$s.Range('A29').Interior.Color=ColorCode 'FFEAC0'
    Fill $s K 7 15 '=DATE(2016,7+3*(ROW()-7),1)' 'mmm yy'
    Fill $s G 7 15 '=YEAR(K7)&" Q"&ROUNDUP(MONTH(K7)/3,0)'
    Fill $s H 7 15 '=SUMIFS(tOrders[Sales],tOrders[Purchase],">="&K7,tOrders[Purchase],"<"&EDATE(K7,3))' $brl
    Fill $s I 7 15 '=COUNTIFS(tOrders[Status],"delivered",tOrders[Purchase],">="&K7,tOrders[Purchase],"<"&EDATE(K7,3))' $int
    Fill $s J 7 15 '=IFERROR(H7/I7,"")' $brl
    Fill $s L 7 15 '=IF(OR(K7<DATE(2017,1,1),K7>=DATE(2018,7,1)),"Partial","Full")'
    Band $s 'G17:L17' '03    Matched January to July comparison'
    Tile $s 'G:H' 18 '2017    /    BRL' '=SUM(B10:B16)' '#,##0.00'
    Tile $s 'I:J' 18 '2018    /    BRL' '=SUM(B22:B28)' '#,##0.00'
    Tile $s 'K:L' 18 'YEAR OVER YEAR' '=IFERROR(I19/G19-1,"")' $pct $teal
    Caption $s 'G21:L21' 'Amber months are sparse or partial. November 2016 is absent.'
    Caption $s 'G22:L22' 'The last delivered purchase was 29 August 2018.'
    Caption $s 'G23:L23' 'Month totals exclude freight and non-delivered orders.'
    Band $s 'G25:L25' '04    Order volume versus basket size   /   Jan to Jul'
    Tile $s 'G:I' 26 'CHANGE IN VOLUME' '=IFERROR(SUM(C22:C28)/SUM(C10:C16)-1,"")' $pct
    Tile $s 'J:L' 26 'CHANGE IN AOV' '=IFERROR((I19/SUM(C22:C28))/(G19/SUM(C10:C16))-1,"")' $pct
    DataBar $s 'C7:C29'

    $s=Tab 'Customer Analysis'
    Base $s 3 'Buyer behaviour' 'Distinct buyers use persistent customer identity. A single observed purchase does not imply churn. Follow-up periods differ.' 39
    Tile $s 'A:D' 5 'BUYERS' '=SUM(tFrequency[Buyers])' $int
    Tile $s 'E:H' 5 'REPEAT BUYERS' '=SUMIFS(tFrequency[Buyers],tFrequency[Frequency],">1")' $int
    Tile $s 'I:L' 5 'REPEAT SHARE' '=IFERROR(E6/A6,0)' $pct $teal
    Band $s 'A8:C8' '01    Orders per buyer'
    Grid $s 9 1 'Frequency|Buyers|Share' 9
    Pull $s A 10 18 'tFrequency[Frequency]' $int
    Pull $s B 10 18 'tFrequency[Buyers]' $int
    Fill $s C 10 18 '=B10/$A$6' $pct
    Band $s 'E8:L8' '02    Recency, frequency and monetary value   /   30 August 2018'
    Grid $s 9 5 'Segment|Buyers|Sales (BRL)|Days since|Buyer share' 5
    $s.Columns.Item(5).ColumnWidth=27
    Pull $s E 10 14 'tSegments[segment]'
    Pull $s F 10 14 'tSegments[buyers]' $int
    Pull $s G 10 14 'tSegments[sales]' $brl
    Pull $s H 10 14 'tSegments[mean_recency_days]' '0.0'
    Fill $s I 10 14 '=F10/$A$6' $pct
    DataBar $s 'I10:I14'
    Caption $s 'E16:L16' 'Recent = 90 days or fewer. High-value repeat = recent, 2+ orders and at least BRL 300.'
    Caption $s 'E17:L17' 'Days since = mean days since the last purchase in the segment.'
    Band $s 'A20:D20' '03    Month-one retention by acquisition cohort'
    Grid $s 21 1 'First month|Acquired|Returned|Retention' 18
    Pull $s A 22 39 'tCohorts[cohort]' 'mmm yyyy'
    Pull $s B 22 39 'tCohorts[acquired]' $int
    Pull $s C 22 39 'tCohorts[active]' $int
    Fill $s D 22 39 '=IFERROR(C22/B22,"")' $pct
    DataBar $s 'D22:D39'
    Tile $s 'F:I' 21 'WEIGHTED NEXT-MONTH RETURN RATE' '=SUM(C22:C39)/SUM(B22:B39)' $pct
    Caption $s 'F24:L24' 'Only cohorts with a complete next month through July 2018.'
    Caption $s 'F25:L25' 'Returned = active in the following calendar month.'
    Caption $s 'F26:L26' 'Lifetime-in-sample repeat rate uses a different time window.'

    $s=Tab 'Product Analysis'
    Base $s 4 'Category performance' 'Delivered lines   /   Orders may span categories. Contribution and cumulative share use merchandise only. Freight is a customer charge.' 85
    $s.Columns.Item(1).ColumnWidth=39
    Tile $s 'A:B' 5 'CATEGORIES REACHING 80%' '=COUNTIF(F9:F82,"<0.8")+1' $int
    Tile $s 'C:E' 5 'ACTIVE CATEGORIES' '=COUNTA(tCategories[Category])' $int
    Tile $s 'F:H' 5 'FREIGHT / MERCHANDISE' '=SUM(tCategories[Freight])/SUM(tCategories[Sales])' $pct
    Grid $s 8 1 'Category|Sales (BRL)|Items|Orders|Share|Cumulative|Freight|Freight %|BRL / order|Sample' 74
    Pull $s A 9 82 'tCategories[Category]'
    Pull $s B 9 82 'tCategories[Sales]' $brl
    Pull $s C 9 82 'tCategories[Items]' $int
    Pull $s D 9 82 'tCategories[Orders]' $int
    Fill $s E 9 82 '=B9/SUM(tCategories[Sales])' $pct
    Fill $s F 9 82 '=SUM($B$9:B9)/SUM(tCategories[Sales])' $pct
    Pull $s G 9 82 'tCategories[Freight]' $brl
    Fill $s H 9 82 '=IFERROR(G9/B9,"")' $pct
    Fill $s I 9 82 '=IFERROR(B9/D9,"")' $brl
    Fill $s J 9 82 '=IF(D9>=100,"100+ orders","Small")'
    DataBar $s 'E9:E82'; DataBar $s 'H9:H82'

    $s=Tab 'Regional Analysis'
    Base $s 5 'Where buyers ordered' 'State and city refer to the delivery customer. Late share excludes unknown outcomes. City names retain source spelling.' 37
    Band $s 'A5:G5' '01    Customer states  /  ranked by merchandise'
    Grid $s 6 1 'State|Sales (BRL)|Orders|AOV|Late|Unknown|Late %' 27
    Pull $s A 7 33 'tStates[State]'
    Pull $s B 7 33 'tStates[Sales]' $brl
    Pull $s C 7 33 'tStates[Orders]' $int
    Fill $s D 7 33 '=IFERROR(B7/C7,"")' $brl
    Pull $s E 7 33 'tStates[Late]' $int
    Fill $s F 7 33 '=C7-INDEX(tStates[Known],ROWS($A$7:A7))' $int
    Fill $s G 7 33 '=IFERROR(E7/(C7-F7),"")' $pct
    DataBar $s 'G7:G33'
    Band $s 'I5:L5' '02    Leading state and city pairs'
    Grid $s 6 9 'State|City|Orders|Sales (BRL)' 20
    $s.Columns.Item(10).ColumnWidth=21
    Pull $s I 7 26 'tCities[customer_state]'
    Pull $s J 7 26 'tCities[customer_city]'
    Pull $s K 7 26 'tCities[orders]' $int
    Pull $s L 7 26 'tCities[sales]' $brl
    Tile $s 'I:L' 28 'LEADING STATE SHARE' '=B7/SUM(B7:B33)' $pct
    Caption $s 'I31:L31' 'Use state and city together for comparisons.'
    Caption $s 'I32:L32' 'No ambiguous postal labels used for mapping.'
}
function MoreReports {
    $s=Tab 'Seller Analysis'
    Base $s 6 'Seller concentration' 'Active sellers have at least one delivered line. Codes are abbreviated labels. Concentration measures the sales mix, not operational risk.' 35
    Tile $s 'A:D' 5 'ACTIVE SELLERS' '=COUNTA(tSellers[Seller])' $int
    Tile $s 'E:H' 5 'TOP TEN SHARE' '=SUM(C10:C19)/SUM(tSellers[Sales])' $pct $teal
    $data=Tab 'Data Sellers'
    $data.Range("G1").Value2="Running share"
    Fill $data G 2 2971 '=SUM($D$2:D2)/SUM(tSellers[Sales])' $pct
    Tile $s 'I:L' 5 'SELLERS REACHING 80%' ('=COUNTIF(''Data Sellers''!G2:G2971,"<0.8")+1') $int
    Band $s 'A8:L8' '01    Top twenty sellers by merchandise sales'
    Grid $s 9 1 'Rank|Seller|Sales (BRL)|Share|Cumulative|Items|Orders|BRL / order|Rated orders|Mean rating|Coverage' 20
    $s.Columns.Item(2).ColumnWidth=19
    Fill $s A 10 29 '=ROW()-9'
    Pull $s B 10 29 'tSellers[Seller]'
    Pull $s C 10 29 'tSellers[Sales]' $brl
    Fill $s D 10 29 '=C10/SUM(tSellers[Sales])' $pct
    Fill $s E 10 29 '=SUM($D$10:D10)' $pct
    Pull $s F 10 29 'tSellers[Items]' $int
    Pull $s G 10 29 'tSellers[Orders]' $int
    Fill $s H 10 29 '=IFERROR(C10/G10,"")' $brl
    Fill $s I 10 29 '=IF(INDEX(tSellers[rated_orders],A10)>=30,INDEX(tSellers[rated_orders],A10),"")' $int
    Fill $s J 10 29 '=IF(ISNUMBER(I10),INDEX(tSellers[mean_score],A10),"")' '0.000'
    Fill $s K 10 29 '=IF(ISNUMBER(I10),"Eligible","Excluded")'
    DataBar $s 'D10:D29'
    Caption $s 'A31:L31' 'Review scores use only single-seller orders with at least 30 rated orders per seller. Multiple reviews are averaged within each order.'
    Caption $s 'A32:L32' 'A rating reflects the whole purchase experience. Blank ratings indicate insufficient eligible reviews.'

    $s=Tab 'Logistics Analysis'
    Base $s 7 'Delivery reliability' 'Delivery timing compares calendar dates. Durations measure elapsed time from purchase to receipt. Reversed sequences are excluded.' 34
    Tile $s 'A:C' 5 'VALID DURATIONS' '=COUNT(tOrders[Days])' $int
    Tile $s 'D:F' 5 'MEAN DAYS' '=AVERAGE(tOrders[Days])' $dec
    Tile $s 'G:I' 5 'MEDIAN DAYS' '=MEDIAN(tOrders[Days])' $dec
    Tile $s 'J:L' 5 'LATE  /  KNOWN' '=IFERROR(B12/SUM(B10:B12),"")' $pct $teal
    Band $s 'A8:F8' '01    Delivered orders and voluntary reviews'
    Grid $s 9 1 'Outcome|Orders|All share|Known share|Rated orders|Avg stars' 4
    $s.Range("A10").Value2='Early';$s.Range("A11").Value2='On Time';$s.Range("A12").Value2='Late';$s.Range("A13").Value2='Unknown'
    Fill $s B 10 13 '=COUNTIFS(tOrders[Status],"delivered",tOrders[Timing],A10)' $int
    Fill $s C 10 13 '=B10/SUM($B$10:$B$13)' $pct
    Fill $s D 10 12 '=B10/SUM($B$10:$B$12)' $pct
    Fill $s E 10 13 '=COUNTIFS(tOrders[Timing],A10,tOrders[Score],">0")' $int
    Fill $s F 10 13 '=IFERROR(AVERAGEIFS(tOrders[Score],tOrders[Timing],A10,tOrders[Score],">0"),"")' '0.000'
    Caption $s 'A15:F15' 'Each rated order has equal weight. Unknown timings stay visible.'
    Caption $s 'A16:F16' 'Score differences are observational. Delays may have other causes.'
    Tile $s 'H:J' 9 'UNKNOWN TIMING' '=B13' $int
    Tile $s 'H:J' 12 'FREIGHT BURDEN' '=SUM(tCategories[Freight])/SUM(tCategories[Sales])' $pct
    Band $s 'A18:L18' '02    Highest category freight shares   /   100+ participating orders'
    Grid $s 19 1 'Category|Orders|Sales (BRL)|Freight|Freight %' 10
    $s.Columns.Item(1).ColumnWidth=35
    $product=Tab 'Product Analysis'
    $product.Range("K8").Value2="Freight rank"
    Fill $product K 9 82 '=IF(D9>=100,H9,"")' $pct
    Fill $s E 20 29 '=LARGE(''Product Analysis''!$K$9:$K$82,ROWS($A$20:A20))' $pct
    foreach($pair in 'A:A','B:D','C:B','D:G'){
        $a,$b=$pair.Split(':')
        $fmt=if($a -eq 'A'){'General'}elseif($a -eq 'B'){$int}else{$brl}
        Fill $s $a 20 29 ('=INDEX(''Product Analysis''!$'+$b+'$9:$'+$b+'$82,MATCH(E20,''Product Analysis''!$K$9:$K$82,0))') $fmt
    }
    DataBar $s 'E20:E29'
    Caption $s 'A31:L31' 'Ratios divide summed freight by summed merchandise. High ratios may reflect small baskets. Freight does not measure actual carrier costs.'

    $s=Tab 'Payment Analysis'
    Base $s 8 'Payment behaviour' 'All payment records across all statuses. Split tenders generate multiple records. Never add payments and merchandise together.' 40
    Band $s 'A5:F5' '01    Tender mix'
    Grid $s 6 1 'Method|Records|Paid (BRL)|Record %|Value %|Multi-pay' 5
    $s.Columns.Item(1).ColumnWidth=19;$s.Columns.Item(3).ColumnWidth=19
    Pull $s A 7 11 'tTenders[payment_type]'
    Pull $s B 7 11 'tTenders[records]' $int
    Pull $s C 7 11 'tTenders[paid]' $brl
    Fill $s D 7 11 '=B7/SUM(tTenders[records])' $pct
    Fill $s E 7 11 '=C7/SUM(tTenders[paid])' $pct
    Pull $s F 7 11 'tTenders[Multi]' $int
    DataBar $s 'E7:E11'
    Tile $s 'H:L' 6 'TOTAL RECORDED PAYMENTS' '=SUM(tTenders[paid])' $brl
    Tile $s 'H:I' 9 'VOUCHER ORDERS' '=SUM(tVouchers[voucher_orders])' $int
    Tile $s 'J:L' 9 'VOUCHER TENDER' '=SUM(tVouchers[voucher_value])' $brl
    Caption $s 'A13:L13' 'Multi-pay counts records with more than one installment. Voucher payments do not establish a discount.'
    Band $s 'A15:E15' '02    Credit card installments'
    Grid $s 16 1 'Installments|Records|Paid (BRL)|Mean paid|Share' 18
    $plans=Import-Csv outputs/sql/Q37.csv | Where-Object payment_type -eq 'credit_card'
    $end=16+$plans.Count
    $i=17;foreach($plan in $plans){$s.Cells.Item($i,1).Formula=[string][double]$plan.payment_installments;$i++}
    Fill $s B 17 $end '=SUMIFS(tPlans[records],tPlans[payment_type],"credit_card",tPlans[payment_installments],A17)' $int
    Fill $s C 17 $end '=SUMIFS(tPlans[paid],tPlans[payment_type],"credit_card",tPlans[payment_installments],A17)' $brl
    Fill $s D 17 $end '=IFERROR(C17/B17,"")' $brl
    Fill $s E 17 $end ('=B17/SUM($B$17:$B$'+$end+')') $pct
    DataBar $s ('E17:E'+$end)
    Caption $s 'F17:L17' 'Zero-installment records are retained and excluded from the valid share below.'
    Tile $s 'G:K' 19 'MULTIPLE INSTALLMENTS  /  VALID CARD RECORDS' '=IFERROR(SUMIFS(tPlans[records],tPlans[payment_type],"credit_card",tPlans[payment_installments],">1")/SUMIFS(tPlans[records],tPlans[payment_type],"credit_card",tPlans[payment_installments],">0"),0)' $pct
    Caption $s 'G23:L23' 'Recorded payments include orders without item detail.'
}
function Reconcile {
    $s=Tab 'KPI Validation'
    Base $s 9 'KPI reconciliation' 'SQL and EDA reference values compared with full-period Excel calculations. Differences are shown before rounding.' 28
    $s.Columns.Item(1).ColumnWidth=31
    $s.Range("B1:E1").EntireColumn.ColumnWidth=18
    Grid $s 6 1 'Measure|Reference|Excel|Difference|Status|Definition' 13
    $labels='Orders|Delivered orders|Order lines|Merchandise (BRL)|Average delivered basket|Delivered buyers|Active sellers|Completion|Repeat buyers|Late among known|Matched sales growth|Early rating|Late rating'.Split('|')
    $defs='All statuses|Status = delivered|Every source item line|Delivered item prices only|Sales / delivered orders|Persistent identities grouped once|One per delivered seller|Delivered / all|Two or more / buyers|Late / classified orders|Jan–Jul 2018 vs 2017|Mean across rated orders|Mean across rated orders'.Split('|')
    $expected=@(99441,96478,112650,13221498.11,137.04,93358,2970,0.9702,0.03,0.0685,1.6159,4.294,2.270)
    $forms=@('=ROWS(tOrders[Status])','=COUNTIFS(tOrders[Status],"delivered")','=SUM(tLines[Lines])','=SUM(tCategories[Sales])','=IFERROR(C10/C8,0)','=SUM(tFrequency[Buyers])','=ROWS(tSellers[Seller])','=C8/C7',"='Customer Analysis'!I6","='Logistics Analysis'!J6","='Sales Analysis'!K19","='Logistics Analysis'!F10","='Logistics Analysis'!F12")
    for($i=0;$i -lt 13;$i++){
        $j=$i+7
        $s.Range("A$j").Value2=$labels[$i]
        $s.Range("B$j").Formula=[string][double]$expected[$i]
        $s.Range("C$j").Formula=$forms[$i]
        $s.Range("D$j").Formula="=C$j-B$j"
        $digits=if($i -in 3,4){2}elseif($i -ge 11){3}elseif($i -ge 7){4}else{0}
        $s.Range("E$j").Formula=('=IF(AND(ISNUMBER(C'+$j+'),ROUND(C'+$j+','+$digits+')=B'+$j+'),"PASS","CHECK")')
        Block $s "F${j}:L$j" $defs[$i] $white $navy 11 $false
    }
    $s.Range('B7:C13').NumberFormat=$int;$s.Range('B10:C11').NumberFormat=$brl
    $s.Range('B14:C17').NumberFormat=$pct;$s.Range('B18:C19').NumberFormat='0.000'
    $s.Range('D7:D19').NumberFormat='0.000000;[Red](0.000000);"-"'
    $s.Range('E7:E19').Interior.Color=$soft
    $s.Range('E7:E19').FormatConditions.Add(1,3,'="CHECK"').Interior.Color=$orange
    Tile $s 'A:B' 21 'PASSED CHECKS  /  13' '=COUNTIF(E7:E19,"PASS")' $int $teal
    Tile $s 'C:E' 21 'ORDER VS ITEM SALES GAP' '=ROUND(SUM(tOrders[Sales])-C10,2)' $brl
    Caption $s 'A24:L24' 'Tolerance: counts exact, currency to cents, rates to 0.01 percentage points, ratings to three decimals.'
    Caption $s 'A25:L25' 'Expected values are the Stage 5 and 6 controls. All actuals are formulas independent of the dashboard selectors.'
}
function ChartOf($s,$area,$source,$labels,$numbers,$title,$kind,$color,$fmt){
    $r=$s.Range($area)
    $obj=$s.ChartObjects().Add(($r.Left+3),($r.Top+2),($r.Width-6),($r.Height-5))
    $obj.Placement=3
    $c=$obj.Chart
    $c.ChartType=$kind
    $series=$c.SeriesCollection().NewSeries()
    $series.Name=$title
    $series.XValues=$source.Range($labels)
    $series.Values=$source.Range($numbers)
    $c.HasLegend=$false
    $c.HasTitle=$true
    $c.ChartTitle.Text=$title
    $c.ChartTitle.Font.Size=13
    $c.ChartTitle.Font.Color=$navy
    $c.ChartArea.Format.Line.Visible=0
    $c.ChartArea.Format.Fill.ForeColor.RGB=$white
    $series.Format.Fill.ForeColor.RGB=$color
    $series.Format.Line.Visible=0
    $axis=$c.Axes(2)
    $axis.TickLabels.NumberFormat=$fmt
    $axis.MinimumScale=0
    $axis.HasMajorGridlines=$true
    $axis.MajorGridlines.Format.Line.ForeColor.RGB=ColorCode 'E0E7EF'
    $c.Axes(1).TickLabels.Font.Size=9
    $axis.TickLabels.Font.Size=9
    if($kind -eq 57){$c.Axes(1).ReversePlotOrder=$true;$axis.TickLabelPosition=-4134}
    if($kind -eq 51){$c.Axes(1).CategoryType=2;$c.Axes(1).TickLabelSpacing=3;$c.Axes(1).TickLabels.NumberFormat='mmm yy'}
    $c.ChartGroups(1).GapWidth=50
}
function Dashboard {
    $s=Tab $pages[0]
    Base $s 1 'Retail sales overview' 'Brazil    /    September 2016 to October 2018    /    Delivered merchandise excludes freight. The nine cards and charts show the full sample.' 42
    $s.Range('A1:L42').ColumnWidth=14.6
    $s.Range('A1:L42').RowHeight=17
    $s.Rows.Item(2).RowHeight=31;$s.Rows.Item(3).RowHeight=22;$s.Rows.Item(4).RowHeight=5
    $x.ActiveWindow.Zoom=75
    $x.ActiveWindow.FreezePanes=$false;$x.ActiveWindow.SplitRow=0
    $labels='COMPLETED MERCHANDISE|ALL ORDERS|DELIVERED ORDERS|AVERAGE ORDER VALUE|DELIVERED BUYERS|ACTIVE SELLERS|DELIVERY COMPLETION|REPEAT BUYERS|LATE AMONG KNOWN'.Split('|')
    $indices=@(10,7,8,11,12,13,14,15,16)
    for($i=0;$i -lt 9;$i++){
        $addr=@('A:D','E:H','I:L')[$i%3]
        $row=5+2*[math]::Floor($i/3)
        $format=if($i -in 0,3){$brl}elseif($i -gt 5){$pct}else{$int}
        $tone=if($i%3 -eq 0){$teal}else{$navy}
        Tile $s $addr $row $labels[$i] ("='KPI Validation'!C"+$indices[$i]) $format $tone
    }
    Band $s 'A11:L11' 'EXPLORE    /    Change amber fields to update the selection strip only. Category is an independent full-period lookup.'
    foreach($pair in 'A12:Year','C12:Month','E12:State','G12:Category'){
        $cell,$label=$pair.Split(':');Block $s $cell $label $navy $white 10 $true -4108
    }
    $ref=Tab 'Documentation'
    $ref.Range('A30').Value2='All'
    $ref.Range('B30').Value2='All'
    Fill $ref A 31 57 '=INDEX(tStates[State],ROW()-30)'
    Fill $ref B 31 104 '=INDEX(tCategories[Category],ROW()-30)'
    $null=$book.Names.Add('StateChoices',"='Documentation'!$"+'A$30:$A$57')
    $null=$book.Names.Add('CategoryChoices',"='Documentation'!$"+'B$30:$B$104')
    ListChoice $s 'B12' 'All,2016,2017,2018' 'All'
    ListChoice $s 'D12' 'All,Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec' 'All'
    ListChoice $s 'F12' '=StateChoices' 'All'
    $s.Range('H12:L12').Merge()
    ListChoice $s 'H12' '=CategoryChoices' 'All'
    $s.Rows.Item(12).RowHeight=23
    $crit='tOrders[Purchase],">="&IF(B12="All",1,DATE(B12,1,1)),tOrders[Purchase],"<"&IF(B12="All",999999,DATE(B12+1,1,1)),tOrders[Mo],IF(D12="All","*",D12),tOrders[State],IF(F12="All","*",F12)'
    Block $s 'A13:C13' 'SELECTED SALES' $soft $navy 10 $true -4108
    Block $s 'D13:F13' 'DELIVERED ORDERS' $soft $navy 10 $true -4108
    Block $s 'G13:I13' 'SELECTED AOV' $soft $navy 10 $true -4108
    Block $s 'J13:L13' 'CATEGORY SALES   /   ALL DATES' $soft $navy 10 $true -4108
    Block $s 'D14:F14' ('=COUNTIFS(tOrders[Status],"delivered",'+$crit+')') $soft $teal 14 $true -4108
    Block $s 'A14:C14' ('=IF(D14=0,"No deliveries",SUMIFS(tOrders[Sales],'+$crit+'))') $soft $teal 14 $true -4108
    Block $s 'G14:I14' '=IFERROR(A14/D14,"No deliveries")' $soft $teal 14 $true -4108
    Block $s 'J14:L14' '=IF(H12="All",SUM(tCategories[Sales]),INDEX(tCategories[Sales],MATCH(H12,tCategories[Category],0)))' $soft $blue 14 $true -4108
    $s.Range('A14:L14').NumberFormat=$brl;$s.Range('D14:F14').NumberFormat=$int
    $s.Rows.Item(14).RowHeight=24
    ChartOf $s 'A15:F26' (Tab 'Sales Analysis') 'A10:A29' 'B10:B29' 'Monthly sales   /   Jan 2017 to Aug 2018*' 51 $teal '"R$" 0,"k"'
    ChartOf $s 'G15:L26' (Tab 'Product Analysis') 'A9:A14' 'B9:B14' 'Leading categories   /   sales' 57 $blue '"R$" 0,"k"'
    ChartOf $s 'A27:F38' (Tab 'Regional Analysis') 'A7:A12' 'B7:B12' 'Leading customer states   /   sales' 57 $teal '"R$" 0.0,,"m"'
    ChartOf $s 'G27:L38' (Tab 'Logistics Analysis') 'A10:A13' 'B10:B13' 'Delivery outcomes   /   orders' 57 $blue '#,##0'
    Caption $s 'A39:L39' '* August 2018 is partial. Sparse 2016 sales appear on Sales Analysis. The calendar tail is excluded. Unknown timing is excluded from the late rate.'
    Block $s 'A40:L40' 'REPORT GUIDE     /     Use the analysis tabs for detail, Pivot Explorer for interactive trends, and KPI Validation for reconciliation.' $navy $white 10
}
function Guide {
    $s=Tab 'Documentation'
    Base $s 10 'Workbook guide' 'Olist Brazilian E-Commerce   /   CC BY-NC-SA 4.0   /   Private portfolio analysis   /   Harisankar P' 105
    Band $s 'A5:L5' '01    How to read this report'
    $notes=@(
    'Executive Dashboard: nine full-sample cards. Year, month and state affect only the three selected figures. Category uses all dates and states.',
    'Use All to reset a selector. No deliveries means no observed completed orders in the selected slice, not evidence of zero demand.',
    'The sales chart starts in January 2017 for continuity. All cards include observed 2016 sales. August 2018 has incomplete coverage.',
    'Pivot Explorer has its own controls. These controls do not change other pages. The model never combines payment and item detail.',
    'Buyers use persistent identity before aggregation. Sellers are counted once. No buyer identifiers are loaded into this report.',
    'Sales = delivered merchandise only. AOV = merchandise / delivered orders. Ratios use totals. Profit and discount rates are unavailable.',
    'Ratings use order averages. Delivery classifications use calendar dates. Invalid timing is suppressed. No causal effects are estimated.')
    for($i=0;$i -lt $notes.Count;$i++){$j=6+$i;Block $s "A${j}:L$j" $notes[$i] $white $navy 11 $false}
    Band $s 'A14:L14' '02    Refresh and audit'
    $notes=@(
    '1   Keep this workbook private. It contains anonymous order detail. Do not redistribute without reviewing dataset terms.',
    '2   Run scripts/prepare_excel_inputs.py with the project Python interpreter if the approved source files are re-exported.',
    '3   If relocated, edit the RootFolder Power Query to point to the project folder, including the trailing backslash.',
    '4   Choose Data > Refresh All. Wait for completion, then refresh the pivot and run Formulas > Calculate Now.',
    '5   Confirm 13 passes and a zero order-vs-item gap in KPI Validation. Review row counts before reporting.',
    '6   Data tabs are Power Query output. Do not edit the rows directly. See docs/excel_dashboard_guide.md for table grains.',
    '7   Row limits, comparison windows and chart ranges are designed for this pinned historical release. Rebuild for a different release.')
    for($i=0;$i -lt $notes.Count;$i++){$j=15+$i;Block $s "A${j}:L$j" $notes[$i] $white $navy 11 $false}
    Band $s 'A24:L24' '03    Source'
    Block $s 'A25:L25' 'https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce' $white $blue
    Band $s 'A29:L29' '04    Selector lists   /   Buyer state and product category'
    $s.Columns.Item(2).ColumnWidth=32
}
function Explorer {
    $s=Tab 'Pivot Explorer'
    Base $s 11 'Delivered sales by buyer state' 'Independent controls for this PivotTable and chart only. Clear both filters to restore all dates and states.' 38
    $s.Columns.Item(2).ColumnWidth=22
    (Tab 'Data Orders').Range('A2:A99442').NumberFormat='dd mmm yyyy'
    $pc=$book.PivotCaches().Create(1,'tOrders',5)
    $pt=$pc.CreatePivotTable($s.Range('A7'),'ptStates')
    $pt.PivotFields('State').Orientation=1
    $measure=$pt.AddDataField($pt.PivotFields('Sales'),'Delivered BRL',-4157)
    $measure.NumberFormat=$brl
    $pt.TableStyle2='PivotStyleMedium9'
    TryStep 'PivotChart' {
        $pt.TableRange1.Select()
        $r=$s.Range('D7:I22')
        $c=$s.ChartObjects().Add($r.Left,$r.Top,$r.Width,$r.Height).Chart
        $c.SetSourceData($pt.TableRange1)
        $c.ChartType=51
        $c.HasLegend=$false
        $c.HasTitle=$true
        $c.ChartTitle.Text='Delivered sales by state (BRL)'
        $c.ShowAllFieldButtons=$false
        $c.SeriesCollection(1).Format.Fill.ForeColor.RGB=$teal
        Note $c.PivotLayout.PivotTable.Name
    }
    TryStep 'State slicer' {
        $sc=$book.SlicerCaches.Add2($pt,'State','pickState',1)
        $r=$s.Range('J7:L22')
        $sl=$sc.Slicers.Add($s,[Type]::Missing,'slState','Buyer state',$r.Top,$r.Left,$r.Width,$r.Height)
        $sl.NumberOfColumns=3
    }
    TryStep 'Timeline' {
        $sc=$book.SlicerCaches.Add2($pt,'Purchase','pickDate',2)
        $r=$s.Range('D24:L31')
        $null=$sc.Slicers.Add($s,[Type]::Missing,'slDate','Purchase date',$r.Top,$r.Left,$r.Width,$r.Height)
    }
    $pt.ClearAllFilters()
    if($pt.PivotFields('State').Orientation -ne 1){$pt.AddFields('State',[Type]::Missing,[Type]::Missing,$true)}
    $pt.Update()
    Note "Rows $($pt.TableRange1.Rows.Count) field $($pt.PivotFields('State').Orientation)"
    $s.Range('D5').Select()
}
function Checks {
    $v=Tab 'KPI Validation'
    foreach($j in 7..19){Note "$j $($v.Range("C$j").Text) $($v.Range("E$j").Text)"}
    Note "Gap $($v.Range('C22').Value2)"
}
function Design {
    $x.Calculation=-4135
    Note 'Reports'
    Reports
    Note 'More reports'
    MoreReports
    Reconcile
    Guide
    $x.CalculateFull()
    Checks
    Note 'Executive'
    Dashboard
    TryStep 'Explorer' {Explorer}
    $x.Calculation=-4105
    $x.CalculateFull()
    (Tab $pages[0]).Activate()
    $book.SaveAs($file,51)
    Note 'Saved'
}
function PivotTotal {
    $r=$pt.TableRange1
    return [math]::Round($r.Cells.Item($r.Rows.Count,2).Value2,2)
}
function Verify {
    if($book.ReadOnly){throw 'Close the dashboard before testing'}
    foreach($n in $loads.Keys){
        $lo=(Tab "Data $n").ListObjects.Item("t$n")
        if(!$lo.QueryTable.Refresh($false) -or $lo.ListRows.Count -ne $loads[$n]){throw "Refresh failed $n"}
        Note "$n $($lo.ListRows.Count)"
    }
    $s=Tab 'Pivot Explorer'
    $pt=$s.PivotTables().Item('ptStates')
    $null=$pt.RefreshTable()
    $pt.ClearAllFilters()
    if($pt.PivotFields('State').Orientation -ne 1){$pt.AddFields('State',[Type]::Missing,[Type]::Missing,$true)}
    $pay=Tab 'Payment Analysis'
    $pay.Range('A35:E40').Interior.Color=$white
    $pay.Range('A35:E40').HorizontalAlignment=-4108
    $pay.Range('A35:E40').Borders.Item(12).Color=$light
    $product=Tab 'Product Analysis'
    $product.Range('K8').Value2='Freight % (100+)'
    $product.Range('K8').ShrinkToFit=$true
    $product.Range('K8').Interior.Color=$navy
    $product.Range('K8').Font.Color=$white
    $pt.Update()
    Note "Rows $($pt.TableRange1.Rows.Count) field $($pt.PivotFields('State').Orientation)"
    Note "Pivot $(PivotTotal) chart $($s.ChartObjects(1).Chart.PivotLayout.PivotTable.Name)"
    $sc=$book.SlicerCaches.Item('pickState')
    try{
        $sc.SlicerItems.Item('SP').Selected=$false
        Note "Without SP $(PivotTotal)"
        if((PivotTotal) -ne 8153864.95){throw "Slicer mismatch"}
    }finally{$sc.ClearAllFilters();$pt.ClearAllFilters();$pt.Update()}
    $sc=$book.SlicerCaches.Item('pickDate')
    try{
        $sc.TimelineState.SetFilterDateRange([datetime]::new(2017,1,1),[datetime]::new(2017,12,31))
        Note "2017 $(PivotTotal)"
        if((PivotTotal) -ne 5962902.01){throw "Timeline mismatch"}
    }finally{$sc.ClearAllFilters();$pt.ClearAllFilters();$pt.Update()}
    Note "Reset $(PivotTotal)"
    if((PivotTotal) -ne 13221498.11){throw "Pivot reset mismatch"}
    $s=Tab 'Executive Dashboard'
    $s.Range('B12').Value2='2017'
    $s.Range('D12').Value2='Jan'
    $s.Range('F12').Value2='SP'
    $s.Range('H12').Value2='health_beauty'
    $x.CalculateFull()
    foreach($a in 'A14','D14','G14','J14'){Note "$a $($s.Range($a).Text)"}
    if([math]::Round($s.Range('A14').Value2,2) -ne 39614.74 -or $s.Range('D14').Value2 -ne 283 -or [math]::Round($s.Range('J14').Value2,2) -ne 1233131.72){throw "Dropdown mismatch"}
    foreach($a in 'B12','D12','F12','H12'){$s.Range($a).Value2='All'}
    $x.CalculateFull()
    Checks
    Note "All $($s.Range('A14').Text) $($s.Range('D14').Text)"
    foreach($n in $pages){
        $errCells=$null
        try{$errCells=(Tab $n).UsedRange.SpecialCells(-4123,16)}catch{}
        if($errCells){throw "$n formula errors $($errCells.Address())"}
    }
    if((Tab 'KPI Validation').Range('A22').Value2 -ne 13 -or (Tab 'KPI Validation').Range('C22').Value2 -ne 0){throw 'KPI failure'}
    $s.Activate()
    $book.Save()
    $book.Close($false);$script:book=$x.Workbooks.Open($file,0,$true)
    Note "Reopened $($book.Worksheets.Count) sheets"
    $x.CalculateFull()
    Checks
    $dir="$root\outputs\excel_preview"
    $null=[IO.Directory]::CreateDirectory($dir)
    foreach($i in 0,10,8,1,2,3,4,5,6,7){
        TryStep "Preview $i" {
            $s=Tab $pages[$i]
            $s.Activate()
            $end=@(40,29,39,32,33,32,31,40,25,25,36)[$i]
            $x.ScreenUpdating=$true
            $x.ActiveWindow.Zoom=100
            $r=$s.Range("A1:L$end")
            $obj=$s.ChartObjects().Add(0,($r.Height+100),$r.Width,$r.Height)
            $r.CopyPicture(1,-4147)
            Start-Sleep -Milliseconds 300
            $null=$obj.Activate()
            $obj.Chart.Paste()
            Start-Sleep -Milliseconds 200
            $null=$obj.Chart.Export("$dir\page$i.png","PNG")
            $obj.Delete()
        }
    }
}
$x=$null;$book=$null
try {
    $null=[IO.Directory]::CreateDirectory("$root\.runtime")
    if($Phase -in 'All','Design' -and (Test-Path $file)){throw 'Move the existing dashboard to a backup before rebuilding'}
    "Stage 7 $Phase" | Set-Content $log
    if($Phase -in 'All','Import'){
        if(!(Test-Path "$root\.runtime")){New-Item -ItemType Directory "$root\.runtime" | Out-Null}
        & $prefix -B scripts\prepare_excel_inputs.py
        if($LASTEXITCODE){throw 'Input preparation failed'}
    }
    $x=New-Object -ComObject Excel.Application
    $x.Visible=$false
    $x.DisplayAlerts=$false
    $x.ScreenUpdating=$false
    Note "Excel $($x.Version) $($x.Build)"
    if($Phase -in 'All','Import'){
        $book=$x.Workbooks.Add()
        ImportTables
        $book.Close($false);$book=$null
    }
    if($Phase -in 'All','Design'){
        $book=$x.Workbooks.Open($cache,0,$false)
        if($book.ReadOnly){throw 'Source cache locked'}
        Design
        $book.Close($false);$book=$null
    }
    if($Phase -in 'All','Verify'){
        $book=$x.Workbooks.Open($file,0,$false)
        Verify
    }
} catch {Note "ERROR $($_.Exception.Message) $($_.ScriptStackTrace)";throw}
finally {
    if($book){$book.Close($false)}
    if($x){$x.Quit();[void][Runtime.InteropServices.Marshal]::ReleaseComObject($x)}
    [GC]::Collect();[GC]::WaitForPendingFinalizers()
}