from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

p=Path("results/core")
s=pd.read_csv(p/"real-paired-intervals.csv")
s=s.query("job=='real-gjrGARCH' and block==20")
order={"M2":"Rolling Student-t","M3":"GAS Student-t","M4":"Pooled LSTM","M5":"Nonlinear feature model"}
colors={"M2":"#9B502A","M3":"#1C695F","M4":"#64579C","M5":"#426582"}
fig,axes=plt.subplots(1,2,sharey=True,figsize=(10.4,5),layout="constrained")
fig.patch.set_facecolor("#fafaf7")
for ax,metric,title,direction in zip(axes,["gain","d99"],["Stock-return density","99% VaR and expected shortfall"],["Higher is better","Lower is better"]):
    for pos,(m,label) in enumerate(order.items()):
        r=s.query("model==@m and measure==@metric").iloc[0]
        ax.errorbar(r.estimate,pos,xerr=[[r.estimate-r.lower],[r.upper-r.estimate]],color=colors[m],
                    fmt="o",markersize=7,lw=2.7,capsize=3)
    ax.set_facecolor("#fafaf7")
    ax.axvline(0,color="#7a8580",ls="--",lw=1)
    ax.set_yticks(list(range(len(order))),list(order.values()))
    ax.set_ylim(3.5,-.5)
    ax.set_title(title,loc="left",fontsize=13,weight="bold")
    ax.set_xlabel(direction,fontsize=10)
    ax.grid(axis="y",alpha=.17)
    ax.spines[["top","right","left"]].set_visible(False)
fig.suptitle("A better density score did not translate into better 99% tail forecasts",
             fontsize=15,fontweight="bold",x=.02,ha="left")
fig.supxlabel("Difference versus fixed Student-t with common GJR volatility. 10 stocks, 1,724 market dates. 95% date-block intervals.",fontsize=9)
fig.savefig(p/"density-and-tail-score.png",dpi=210)
