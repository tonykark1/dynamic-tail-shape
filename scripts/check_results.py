import csv,math,re
from pathlib import Path
def select(file,**values):
    with open('expansion/'+file,encoding='utf-8-sig') as f:
        rows=[r for r in csv.DictReader(f) if all(r[k]==v for k,v in values.items())]
    if len(rows)!=1:raise ValueError((file,values,len(rows)))
    return rows[0]
def check(ok,details):
    if not ok:raise ValueError(details)
def us(m,period):
    return select('long-v1/summary.csv',subset='all',filter='gjr',model='M3',measure=m,period=period,block='20')
def intl(m,split,contrast='I1_I2_M3_minus_M1'):
    ext=split in ['Asia-Pacific','market:jp','market:au','market:hk','market:se']
    p='intl-v1/extension/contrasts-extension.csv' if ext else 'intl-v1/contrasts-v5.csv'
    return select(p,measure=m,split=split,contrast=contrast)
for region,expected,pct in [('US',[389,346,431,438,295,596],94),('all',[420,375,466,353,191,559],86),('Asia-Pacific',[337,298,380,260,126,389],93)]:
    if region=='US':
        a,b=us('log_score','pre2013'),us('fz99','pre2013')
        joint=select('long-v1/v3/pooled/contrasts-pooled.csv',measure='log_density',period='pre2013',contrast='P1_J3P_minus_J1')
    else:
        a,b=intl('log_density',region),intl('fz99',region)
        joint=intl('log_density',region,'J3P_minus_J1')
        check(min(float(t['lower_bonf']) for t in (a,b))>0,region)
    check([round(float(t[k])*100000) for t in (a,b) for k in ('estimate','lower','upper')]==expected,region)
    check(round(100*(1-float(joint['estimate'])/float(a['estimate'])))==pct,region)
    print('Europe' if region=='all' else region, 'OK')
with open('docs/market-results.csv') as f: rows=list(csv.DictReader(f))
check(len({r['Market'] for r in rows})==len(rows)==16,'market count')
for r in rows:
    m=r['Market']
    if m=='us':a,b=us('log_score','all'),us('fz99','all')
    elif m in ('ca','in','kr','br'):
        p='v7/v7-confirm-'+m+'/'
        a,b=[select(p+'contrasts.csv',measure=k,contrast='M3_L - M1_L',set='key') for k in ('log_density','fz99')]
        check(str(r['Stock_days'])+' matched stock-days' in Path('expansion/'+p+'RESULTS.md').read_text(encoding='utf8'),m)
    else:a,b=intl('log_density','market:'+m),intl('fz99','market:'+m)
    if 'mean_stocks' in a:check(round(float(a['mean_stocks'])*int(a['dates']))==int(r['Stock_days']),m)
    for k,t,j in [('Log_gain',a,'estimate'),('FZ99_change',b,'estimate'),('Lower95',b,'lower'),('Upper95',b,'upper')]:
        check(math.isclose(float(r[k]),float(t[j]),abs_tol=1e-12),m)
check([sum(int(r[k]) for r in rows) for k in ('Stocks','Stock_days')]==[1602,7347944],'sample totals')
check([sum(float(r[k])>0 for r in rows) for k in ('Log_gain','FZ99_change','Lower95')]==[16,13,12],'market signs')
print('Descriptive market comparison OK')
