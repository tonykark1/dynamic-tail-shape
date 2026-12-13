from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
p=Path("results/core")
d=pd.read_csv(p/"daily-real-scores.csv")
rng=np.random.default_rng(9051)
n=d.date.nunique()
ids=(rng.integers(n,size=(1999,(n+19)//20,1))+np.arange(20)).reshape(1999,-1)[:,:n]%n
rec=[]
for vol,g in d.groupby("job"):
    for outcome in ["gain","d975","d99"]:
        a=g.pivot(index="date",columns="model",values=outcome).dropna(axis=1,how="all")
        for model,ref in [("M3","M2"),("M4","M3"),("M4","M5")]:
            v=(a[model]-a[ref]).to_numpy()
            assert len(v)==n and np.isfinite(v).all()
            lo,hi=np.quantile(v[ids].mean(axis=1),[.025,.975])
            rec.append([vol,model,ref,outcome,v.mean(),lo,hi,n])
cols="job model reference measure estimate lower upper dates".split()
pd.DataFrame(rec,columns=cols).to_csv(p/"direct-comparisons-independent.csv",index=False)
df=pd.read_csv(p/"forecasts.csv.gz",usecols=["job","model","split","asset","date","sigma","nu","q99","realized","hit99","truth"],low_memory=False)
fig,ax=plt.subplots(2,1,figsize=(9.5,6.3),sharex=True,layout="constrained")
s=df.query("job=='real-gjrGARCH' and model=='M3' and asset=='AAPL' and split=='test'").copy()
s.date=pd.to_datetime(s.date);s=s.sort_values("date")
ax[0].plot(s.date,s.nu,color="#276962",label="GAS degrees of freedom");ax[0].set_ylabel("Degrees of freedom")
q=ax[0].twinx();q.plot(s.date,s.sigma,color="#b57c53",alpha=.45);q.set_ylabel("Volatility (% daily)",color="#855435")
ax[1].plot(s.date,s.realized,color="#768084",alpha=.75,lw=.6,label="Realized log return")
ax[1].plot(s.date,s.q99,color="#276962",lw=1.1,label="1% forecast quantile")
hit=s.hit99.astype(bool);ax[1].scatter(s.date[hit],s.realized[hit],color="#a64032",s=12,label="Breach",zorder=3)
ax[1].set_ylabel("Daily log return (%)");ax[1].legend(loc="lower right",fontsize=8)
fig.suptitle("AAPL | GAS shape, shared GJR volatility and 99% VaR breaches")
fig.savefig(p/"real-shape-and-breaches.png",dpi=170)
