"""Read-only PostgreSQL 18 review. No plan text or row-level exports."""
from pathlib import Path
import sys,re,statistics as st,csv
sys.path.insert(0,str(Path('scripts').resolve()))
from retail_db import ROOT,connect
out=Path(sys.argv[1])
jobs={}
for f in sorted((ROOT/'sql').glob('*.sql')):
 parts=re.split(r'^-- Q(\d\d) ',f.read_text(encoding='utf8'),flags=re.M)
 for key,body in zip(parts[1::2],parts[2::2]):
  jobs[key]=body.split('\n',1)[1].strip()
assert list(jobs)==[f'{i:02}' for i in range(1,41)]
def nodes(n):
 yield n
 for x in n.get('Plans',[]):yield from nodes(x)
rows=[]
with connect('retail_reader') as c,c.transaction():
 c.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY')
 c.execute('SET LOCAL search_path=pg_catalog,analytics')
 c.execute("SET LOCAL statement_timeout='90s'")
 print('version',c.info.server_version,flush=True)
 for key in ['01','06','12','18','23','29','32','36']:
  times=[];plans=[];buffers=[];ops=set();indexes=set()
  for run in range(3):
   d=c.execute('EXPLAIN (ANALYZE,BUFFERS,FORMAT JSON) '+jobs[key]).fetchone()[0][0]
   plan=d['Plan']
   times.append(d['Execution Time']);plans.append(d['Planning Time'])
   buffers.append('/'.join(str(plan.get(k,0)) for k in ['Shared Hit Blocks','Shared Read Blocks','Temp Read Blocks','Temp Written Blocks']))
   for n in nodes(plan):
    if any(a in n['Node Type'] for a in ['Scan','Join','Loop']):ops.add(n['Node Type']+' '+n.get('Join Type',''))
    if 'Index Name' in n:indexes.add(n['Index Name'])
  rows.append('| Q'+key+' | '+str(round(st.median(plans),3))+' | '+' / '.join(str(x) for x in (min(times),st.median(times),max(times)))+' | '+', '.join(sorted(ops))+' | '+(', '.join(sorted(indexes)) or 'None')+' | '+' · '.join(buffers)+' |')
  print(rows[-1],flush=True)
 (out/'docs/database_performance_report.md').write_text("""# PostgreSQL 18 | Historical retail workload

Eight existing queries, three consecutive read-only EXPLAIN ANALYZE BUFFERS runs each. Times are milliseconds. The final column lists shared hits / shared reads / temp reads / temp writes in blocks for runs 1, 2 and 3. Each total comes from the root node to avoid counting its children twice.

| Query | Median planning | Execution min / median / max | Scans and joins | Indexes | Buffers |
|---|---:|---|---|---|---|
"""+'\n'.join(rows)+"""

The first run may warm the cache. Reads count PostgreSQL requests and can be satisfied by the operating system. Broad aggregates often favour a sequential pass, avoiding many random lookups. A hash join builds a lookup for one input. Temporary writes merit investigation under a representative workload. Timings include instrumentation, exclude delivery to a BI client and reflect one local session. No index changes or speedup claims.
""",encoding='utf8')
 audit=[]
 for key,sql in jobs.items():
  with c.transaction():
   cur=c.execute(sql)
   with (ROOT/f'outputs/sql/Q{key}.csv').open(encoding='utf8',newline='') as f:
    reader=csv.reader(f);header=next(reader)
    baseline=sum(1 for _ in reader)
   audit.append([key,cur.rowcount,baseline,cur.rowcount==baseline and [x.name for x in cur.description]==header])
 print('Re-executed',len(audit),'shape matched',sum(x[-1] for x in audit),[x[0] for x in audit if not x[-1]])
 with (out/'private/sql-audit.csv').open('w',newline='') as f:csv.writer(f).writerows(audit)
