"""Recreate the original CSV-based dashboard in a NEW ignored folder."""
from pathlib import Path
import pandas as pd, json, hashlib
project=Path(__file__).resolve().parents[1]
root=project/'outputs'/'retail_bi'
root.mkdir(exist_ok=False,parents=True)
data=root/'PrivateData'
data.mkdir(exist_ok=True)
def read(name,cols):
 return pd.read_csv(project/'data/processed'/f'{name}.csv',usecols=cols.split(),dtype=str)
o=read('order_summary','order_id customer_id customer_unique_id order_status order_purchase_timestamp merchandise_value average_review_score').merge(read('customers','customer_id customer_state'),validate='1:1').merge(read('orders','order_id delivery_status delivery_duration_days'),validate='1:1')
o['OrderNo']=range(1,len(o)+1)
o['BuyerNo']=pd.factorize(o.customer_unique_id)[0]+1
o['Month']=o.order_purchase_timestamp.str[:7]
o['Year']=o.Month.str[:4]
o['SalesBRL']=pd.to_numeric(o.merchandise_value).where(o.order_status.eq('delivered'))
o['OrdersDelivered']=o.order_status.eq('delivered').astype(int)
o['Rating']=pd.to_numeric(o.average_review_score,errors='coerce').where(o.OrdersDelivered.eq(1))
o['Days']=pd.to_numeric(o.delivery_duration_days,errors='coerce').where(o.OrdersDelivered.eq(1))
o=o.rename(columns={'customer_state':'State','delivery_status':'Outcome'})
o=o[['OrderNo','BuyerNo','Year','Month','State','Outcome','SalesBRL','OrdersDelivered','Rating','Days','order_id']]
keys=o[['order_id','OrderNo','OrdersDelivered']]
l=read('order_items','order_id product_id seller_id price freight_value').merge(read('products','product_id category'),validate='m:1').merge(keys,validate='m:1')
l['Seller']='S-'+l.seller_id.str[:10]
assert l.Seller.nunique()==l.seller_id.nunique()
l['Category']=l.category.str.replace('_',' ',regex=False)
l['ItemBRL']=pd.to_numeric(l.price).where(l.OrdersDelivered.eq(1))
l['FreightBRL']=pd.to_numeric(l.freight_value).where(l.OrdersDelivered.eq(1))
l=l[['OrderNo','Seller','Category','ItemBRL','FreightBRL']]
p=read('payments','order_id payment_type payment_value').merge(keys,validate='m:1')
p['Method']=p.payment_type.str.replace('_',' ',regex=False)
p['PaidBRL']=pd.to_numeric(p.payment_value)
p=p[['OrderNo','Method','PaidBRL']]
o=o.drop(columns='order_id')
d=o[o.OrdersDelivered==1]
r=d.BuyerNo.value_counts()
months=d.groupby('Month').SalesBRL.sum()
growth=months.loc['2018-01':'2018-07'].sum()/months.loc['2017-01':'2017-07'].sum()-1
checks=[len(o),len(d),len(l),round(d.SalesBRL.sum(),2),round(d.SalesBRL.mean(),2),len(r),l[l.ItemBRL.notna()].Seller.nunique(),round(100*len(d)/len(o),2),round(100*(r>1).mean(),2),round(100*(d.Outcome=='Late').sum()/d.Outcome.isin(['Early','On Time','Late']).sum(),2),round(100*growth,2),*[round(d[d.Outcome==x].Rating.mean(),3) for x in ['Early','Late']]]
print([float(v) for v in checks],len(p),p.PaidBRL.sum())
assert checks==[99441,96478,112650,13221498.11,137.04,93358,2970,97.02,3,6.85,161.59,4.294,2.270]
assert len(p)==103886 and round(p.PaidBRL.sum(),2)==16008872.12 and round(l.ItemBRL.sum(),2)==checks[3]
frames={'Orders':o,'Items':l,'Payments':p}

o['AllOrders']=1
frames['Buyers']=d[['OrderNo','BuyerNo']].rename(columns={'BuyerNo':'DeliveredBuyer'})
o['Completion']=o.OrdersDelivered
o['LateFlag']=o.Outcome.eq('Late').astype(float).where(o.Outcome.isin(['Early','On Time','Late']) & o.OrdersDelivered.eq(1))
o['DeliveryGroup']=o.Outcome.where(o.OrdersDelivered.eq(1),'Not delivered')
o.drop(columns=['BuyerNo','Outcome'],inplace=True)
o['OrdersDelivered']=o.OrdersDelivered.where(o.OrdersDelivered==1)
frames['Items']=l=l[l.ItemBRL.notna()].copy()
l['ActiveSeller']=l.pop('Seller')
l['Units']=l.ItemBRL.notna().astype(int)
frames['Snapshot']=pd.DataFrame([{'RepeatShare':(r>1).mean(),'MatchedGrowth':growth,'RepeatBuyers':(r>1).sum()}])
def dump(path,v):
 path.parent.mkdir(exist_ok=True,parents=True)
 path.write_text(json.dumps(v,indent=2,ensure_ascii=False),encoding='utf8')
def uid(s):return hashlib.sha256(s.encode()).hexdigest()[:20]
sm=root/'Retail.SemanticModel'
rp=root/'Retail.Report'
rd=rp/'definition'
schemas=['https://developer.microsoft.com/json-schemas/fabric/item/pbipProperties/1.0.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/1.4.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/pagesMetadata/1.0.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/report/2.1.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/versionMetadata/1.0.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.1.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definitionProperties/2.0.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/semanticModel/definitionProperties/1.0.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/formattingObjectDefinitions/1.3.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/formattingObjectDefinitions/1.4.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/semanticQuery/1.2.0/schema.json', 'https://developer.microsoft.com/json-schemas/fabric/item/report/definition/semanticQuery/1.3.0/schema.json']
def schema(key):
 return next(u for u in schemas if '/'+key+'/' in u)
dump(root/'Retail.pbip',{'version':'1.0','artifacts':[{'report':{'path':'Retail.Report'}}],'settings':{'enableAutoRecovery':True}})
dump(rp/'definition.pbir',{'$schema':schema('report/definitionProperties'),'version':'4.0','datasetReference':{'byPath':{'path':'../Retail.SemanticModel'}}})
dump(sm/'definition.pbism',{'$schema':schema('semanticModel/definitionProperties'),'version':'1.0','settings':{}})
dump(rd/'version.json',{'$schema':schema('versionMetadata'),'version':'2.0.0'})
dump(rd/'report.json',{'$schema':schema('report/2.1.0'),'themeCollection':{'baseTheme':{'name':'CY24SU10','reportVersionAtImport':'5.59','type':'SharedResources'}},'settings':{'useStylableVisualContainerHeader':True,'useEnhancedTooltips':True}})
tables=[]
money='"R$" #,##0.00'
formats={}
for n,df in frames.items():
 path=data/(n+'.csv')
 df.to_csv(path,index=False,float_format='%.12g')
 cols=[];types=[]
 for c in df:
  typ='string' if c in ['State','DeliveryGroup','Year','Month','Method','Seller','ActiveSeller','Category'] else 'decimal' if c.endswith('BRL') else 'double' if c in ['Days','Rating','Completion','LateFlag','MatchedGrowth','RepeatShare'] else 'int64'
  fmt=money if typ=='decimal' else '0.00%' if c in ['LateFlag','Completion','RepeatShare','MatchedGrowth'] else '0.00' if typ=='double' else '#,##0'
  formats[c]=fmt
  col=dict(name=c,sourceColumn=c,dataType=typ,summarizeBy='none' if typ=='string' or c in ['OrderNo','DeliveredBuyer'] else 'average' if typ=='double' else 'sum',isHidden=c in ['OrderNo','DeliveredBuyer'])
  if typ!='string':col['formatString']=fmt
  if c=='State':col['dataCategory']='StateOrProvince'
  cols.append(col)
  types.append('{"'+c+'",'+{'string':'type text','int64':'Int64.Type','decimal':'Currency.Type','double':'type number'}[typ]+'}')
 m=['let','    Raw = Csv.Document(File.Contents("'+str(path)+'"),[Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),','    Headers = Table.PromoteHeaders(Raw, [PromoteAllScalars=true]),','    Typed = Table.TransformColumnTypes(Headers,{'+','.join(types)+'},"en-US")','in','    Typed']
 tables.append(dict(name=n,columns=cols,partitions=[dict(name=n,mode='import',source=dict(type='m',expression=m))]))
rels=[dict(name='OrderTo'+n,fromTable=n,fromColumn='OrderNo',toTable='Orders',toColumn='OrderNo',crossFilteringBehavior='oneDirection',fromCardinality='many',toCardinality='one') for n in ['Items','Payments','Buyers']]
dump(sm/'model.bim',dict(name='Retail',compatibilityLevel=1567,model=dict(culture='en-US',defaultPowerBIDataSourceVersion='powerBI_V3',sourceQueryCulture='en-US',tables=tables,relationships=rels,annotations=[dict(name='__PBI_TimeIntelligenceEnabled',value='0')])))

navy='#16324F';teal='#008C95';blue='#3478B8';gold='#E69F00';white='#FFFFFF';gray='#F2F4F7'
def lit(x):
 v="'"+x.replace("'","''")+"'" if isinstance(x,str) else str(x).lower() if isinstance(x,bool) else str(x)+'D'
 return {'expr':{'Literal':{'Value':v}}}
def color(x):return {'solid':{'color':lit(x)}}
def obj(**kw):return [{'properties':kw}]
def bg(c):return obj(show=lit(True),color=color(c),transparency=lit(0))
pages=[];regions={}
def emit(v,x,y,w,h):
 name=uid(page+str(len(regions[page])))
 for a,b,c,d0 in regions[page]:assert x+w<=a or a+c<=x or y+h<=b or b+d0<=y,(x,y,a,b)
 assert x+w<=1440 and y+h<=880
 regions[page].append((x,y,w,h))
 z=len(regions[page])*1000
 dump(rd/'pages'/page/'visuals'/name/'visual.json',{'$schema':schema('visualContainer'),'name':name,'position':dict(x=x,y=y,width=w,height=h,z=z,tabOrder=z),'visual':v})
def banner(label,x,y,w,h,bgcolor,sz,ink=white):
 runs=[dict(value=label,textStyle=dict(fontFamily='Segoe UI Semibold',fontSize=str(sz)+'pt',color=ink))]
 emit(dict(visualType='textbox',objects={'general':obj(paragraphs=[dict(textRuns=runs)])},visualContainerObjects={'background':bg(bgcolor)}),x,y,w,h)
def start(n,title,sub):
 global page
 page=uid(title);pages.append(page);regions[page]=[]
 dump(rd/'pages'/page/'page.json',{'$schema':schema('page'),'name':page,'displayName':title,'displayOption':'FitToPage','height':880,'width':1440,'objects':{'background':obj(color=color(gray),transparency=lit(0))}})
 banner('  OLIST    /    '+title,20,16,950,62,navy,24)
 banner('  BRAZIL     •     RETAIL ANALYTICS       /       0'+str(n),980,16,440,62,teal,15)
 banner('  '+sub,20,86,1400,40,white,13,navy)
def projection(s):
 n,c,*fn=s.split('.');assert c in frames[n].columns
 f={'Column':{'Expression':{'SourceRef':{'Entity':n}},'Property':c}}
 ref=n+'.'+c
 if fn:
  func=fn[0];num={'Sum':0,'Avg':1,'Count':2,'Max':4,'CountNonNull':5}[func]
  f={'Aggregation':{'Expression':f,'Function':num}}
  ref=func+'('+ref+')'
 return dict(field=f,queryRef=ref,nativeQueryRef=ref)
def vis(kind,title,roles,box,tone=teal,sort=None):
 state={k:{'projections':[projection(s)]} for k,s in roles.items()}
 query={'queryState':state}
 if sort:query['sortDefinition']={'sort':[dict(field=projection(sort[0])['field'],direction=sort[1])]}
 co={'title':obj(show=lit(True),text=lit(title),fontColor=color(navy),fontSize=lit(13),bold=lit(True),alignment=lit('center' if kind=='card' else 'left')),'background':bg(white)}
 objects={}
 if kind=='card':objects={'labels':obj(color=color(tone),fontSize=lit(25),labelDisplayUnits=lit(1)),'categoryLabels':obj(show=lit(False))}
 elif kind=='slicer':objects={'header':obj(show=lit(False)),'data':obj(mode=lit('Dropdown'))}
 else:
  objects={'dataPoint':obj(defaultColor=color(tone)),'categoryAxis':obj(showAxisTitle=lit(False)),'valueAxis':obj(showAxisTitle=lit(False))}
 emit(dict(visualType=kind,query=query,objects=objects,visualContainerObjects=co),*box)
def cards(rows):
 for i,(label,f) in enumerate(rows):vis('card',label,{'Values':f},(20+i*282,138,272,114),[teal,navy,blue,navy,teal][i])
def chart(title,cat,val,box,tone=teal,kind='clusteredBarChart'):
 vis(kind,title,{'Category':cat,'Y':val},box,tone,(cat,'Ascending') if cat=='Orders.Month' else (val,'Descending'))
def footer(msg):
 for i,(s,t) in enumerate([('Orders.Year','Purchase year'),('Orders.State','Buyer state')]):vis('slicer',t,{'Values':s},(20+260*i,768,250,96))
 banner('  '+msg,540,768,880,52,navy,12)
 banner('  HARISANKAR P      /      Olist Brazilian E-Commerce      •      CC BY-NC-SA 4.0',540,828,880,36,white,11,navy)
sales='Orders.SalesBRL.Sum';deliv='Orders.OrdersDelivered.Sum';avg='Orders.SalesBRL.Avg'
start(1,'Executive Overview','Delivered merchandise excludes freight. Purchase dates span Sep 2016 to Oct 2018. August 2018 is partial.')
cards([('Merchandise sales',sales),('All orders','Orders.AllOrders.Sum'),('Delivered orders',deliv),('Average basket',avg),('Completion rate','Orders.Completion.Avg')])
chart('Monthly merchandise sales  /  BRL','Orders.Month',sales,(20,264,910,490),teal,'lineChart')
chart('Sales by buyer state  /  BRL','Orders.State',sales,(942,264,478,490),blue)
footer('Filter by year and state. Use the page tabs to explore customers and operations.')
start(2,'Sales & Customers','Buyer counts use persistent identities. The three full-period cards stay fixed when you filter.')
cards([('Delivered buyers','Buyers.DeliveredBuyer.Count'),('Items delivered','Items.Units.Sum'),('Repeat buyers • full','Snapshot.RepeatBuyers.Max'),('Repeat rate • full','Snapshot.RepeatShare.Max'),('Jan–Jul YoY • fixed','Snapshot.MatchedGrowth.Max')])
chart('Category sales  /  BRL','Items.Category','Items.ItemBRL.Sum',(20,264,655,490))
chart('Distinct delivered buyers by month','Orders.Month','Buyers.DeliveredBuyer.Count',(687,264,733,490),blue,'clusteredColumnChart')
footer('YoY compares Jan–Jul 2018 with 2017. Category selection affects item figures only.')
start(3,'Operations','Delivery KPIs cover delivered orders. Payment values include all statuses. Freight is the customer charge.')
cards([('Active sellers','Items.ActiveSeller.Count'),('Late • known only','Orders.LateFlag.Avg'),('Mean days','Orders.Days.Avg'),('Rating out of 5','Orders.Rating.Avg'),('Payments recorded','Payments.PaidBRL.Sum')])
chart('Seller sales  /  BRL','Items.ActiveSeller','Items.ItemBRL.Sum',(20,264,465,490),teal)
chart('Delivered orders by outcome','Orders.DeliveryGroup',deliv,(497,264,455,490),blue)
chart('Payments by method  /  BRL','Payments.Method','Payments.PaidBRL.Sum',(964,264,456,490),teal)
footer('Seller and payment selections affect their own records. Ratings are order averages.')
dump(rd/'pages/pages.json',{'$schema':schema('pagesMetadata'),'pageOrder':pages,'activePageName':pages[0]})
print('Visuals',sum(map(len,regions.values())))
