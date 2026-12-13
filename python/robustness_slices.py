from pathlib import Path
import numpy as np
import pandas as pd
root=Path("results/core")
cols=["job","model","i","date","split","asset","realized","log_density","fz99","sigma"]
rows=pd.read_csv(root/"forecasts.csv.gz",usecols=cols).query("job=='real-gjrGARCH'")
base=rows.query("model=='M1'").set_index(["date","asset"])
assert not base.index.duplicated().any()
x=rows.join(base[["log_density","fz99"]],on=["date","asset"],rsuffix="_base")
x["gain"]=x.log_density-x.log_density_base
x["delta99"]=x.fz99-x.fz99_base
vol=base.groupby("date").sigma.mean()
val=base.query("split=='validation'").index.get_level_values("date").unique()
cutoff=vol.loc[val].quantile(.8)
Y=base.query("split=='test'").groupby("date").realized.mean().abs().sort_values(ascending=False)
excluded=set(Y.index[:int(np.ceil(.01*len(Y)))])
s=x.query("split=='test'").copy()
groups={"high lagged forecast volatility":s.date.map(vol)>cutoff,
        "low lagged forecast volatility":s.date.map(vol)<=cutoff,
        "without largest 1% of absolute portfolio return dates":~s.date.isin(excluded)}
out=[]
for k,mask in groups.items():
    for m,g in s[mask].groupby("model"):
        out.append([k,m,g.date.nunique(),len(g),g.gain.mean(),g.delta99.mean(),cutoff])
pd.DataFrame(out,columns=["slice","model","dates","asset_days","mean_log_gain","mean_fz99_difference",
                          "validation_volatility_cutoff"]).to_csv(root/"volatility-and-influence.csv",index=False)
e=pd.read_csv(root/"egarch-forecasts.csv.gz")
b=e.query("model=='M1'").set_index(["date","asset"])
r=e.join(b[["log_density","fz99"]],on=["date","asset"],rsuffix="_ref")
r["gain"]=r.log_density-r.log_density_ref
r["risk"]=r.fz99-r.fz99_ref
rng=np.random.default_rng(9031)
n=e.date.nunique()
ids=(rng.integers(n,size=(1999,(n+19)//20,1))+np.arange(20)).reshape(1999,-1)[:,:n]%n
out=[]
for m,g in r.groupby("model"):
    d=g.groupby("date")[["gain","risk"]].mean()
    for name,v in d.items():
        lo,hi=np.quantile(v.to_numpy()[ids].mean(axis=1),[.025,.975])
        out.append([m,name,v.mean(),lo,hi,n])
pd.DataFrame(out,columns=["model","measure","estimate","lower","upper","dates"]).to_csv(root/"egarch-intervals.csv",index=False)
