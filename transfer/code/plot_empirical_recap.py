from pathlib import Path
import json

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

root = Path("outputs/dynamic-t-empirical-v1")
eligible = root / "eligible"
monthly = eligible / "monthly-refit-v1"
factorial = monthly / "location-scale-factorial-v1"
out = root / "visual-recap"
out.mkdir(exist_ok=True)
ink, paper, teal, rust, gray = "#172F39", "#FAF8F1", "#00756B", "#AA482F", "#536770"
plt.rcParams.update({"font.family":"Segoe UI","text.color":ink,"axes.labelcolor":ink,
    "xtick.color":gray,"ytick.color":ink,"axes.facecolor":paper,"figure.facecolor":paper})


def page(title, subtitle, height=7.5):
    f, axes = plt.subplots(1, 2, figsize=(13, height), gridspec_kw={"wspace": .48})
    f.subplots_adjust(left=.24,right=.954,top=.77,bottom=.17)
    f.text(.055,.936,title,fontsize=28,fontweight="bold")
    f.text(.055,.88,subtitle,fontsize=13,color=gray)
    return f,axes


def export(f, name, note):
    f.text(.055,.047,note,fontsize=10.5,color=gray)
    f.savefig(out/name,dpi=140,facecolor=paper)
    plt.close(f)


def axis(ax,title,label):
    ax.set_title(title,loc="left",fontweight="bold",fontsize=15,pad=15)
    ax.set_xlabel(label,labelpad=9)
    ax.spines[:].set_visible(False)
    ax.tick_params(length=0,pad=8)
    ax.set_axisbelow(True)
    ax.grid(axis="x",color="#DEE2DB",linewidth=.8)


def forest(ax, entries,title,label):
    axis(ax,title,label)
    ax.axvline(0,color=gray,lw=1,ls="--")
    for i,(name,mid,low,high) in enumerate(entries):
        color=teal if high<0 else rust if low>0 else gray
        ax.errorbar(mid,i,xerr=[[max(mid-low,0)],[max(high-mid,0)]],fmt="o",
                    color=color,lw=2.1,capsize=4,markersize=7)
    ax.set_yticks(range(len(entries)),[e[0] for e in entries])
    ax.invert_yaxis()
    ax.margins(y=.15,x=.12)


def point(label,r,field="estimate"):
    return label,float(r[field]),float(r.lower),float(r.upper)


def pick(file, **criteria):
    x=pd.read_csv(file)
    for k,v in criteria.items():
        x=x[x[k]==v]
    assert len(x)==1,(file,criteria)
    return x.iloc[0]


status=json.loads((eligible/"run-status.json").read_text())
assert status["run_names"]==61
reserve=pd.read_csv(root/"reserve-split-v2/scale-status.csv")
assert reserve.success.sum()==13
f,(a,b)=page("From 100 archived names to 74 real equities",
             "Roster screening, forecast execution and the evidence tracker")
axis(a,"The first 100-name panel","Equities")
names=["Archived panel","Pre-score candidates","Matched across 3 filters","GJR + separate reserve"]
counts=[100,status["eligible_total"],status["run_names"],status["run_names"]+int(reserve.success.sum())]
a.barh(names,counts,color=[gray,gray,teal,teal],height=.5)
a.invert_yaxis();a.set_xlim(0,112)
for i,n in enumerate(counts): a.text(n+2,i,str(n),va="center",fontweight="bold")
axis(b,"Tracker through the latest run","Completed items")
done=[26,36,44,52]
labels=["Original tracker","61-name run and challengers","Refits and skew","Latest real-data checks"]
b.barh(labels,done,color=[gray,gray,gray,teal],height=.5)
b.invert_yaxis();b.set_xlim(0,62)
for i,(n,d) in enumerate(zip(done,[59,76,84,92])):
    b.text(n+1,i,f"{n}/{d}",va="center",fontweight="bold")
export(f,"01-coverage.png","The 61-name run took 175.74 s with eight workers. The reserve run shares historical dates and stays separate.")

f,(a,b)=page("What did changing the tails buy?",
             "61 equities · 1,724 historical sessions · shared, frozen GJR-GARCH volatility",8.2)
scores=eligible/"paired-block-intervals.csv"
items=[]
for metric,label in [("nll","Full NLL"),("cnll","1% censored NLL"),("fz95","95% FZ0"),("fz975","97.5% FZ0"),("fz99","99% FZ0")]:
    items.append(point(label,pick(scores,filter="gjrGARCH",model="M3",metric=metric,block=20),field="mean"))
forest(a,items,"Ordinary GAS versus fixed","Score difference")
items=[point("Rolling 250",pick(scores,filter="gjrGARCH",model="M2",metric="fz99",block=20),field="mean"),
       point("Ordinary GAS",pick(scores,filter="gjrGARCH",model="M3",metric="fz99",block=20),field="mean")]
for name,folder in [("Stock-level shrinkage","partial-pooling-gas-v1"),("Regularized GAS","regularized-gas-v1"),
                    ("Censored likelihood","censored-gas-v1"),("Direct / hybrid FZ0","risk-objective-gas-v1")]:
    r=pick(eligible/folder/"retrospective-paired-results.csv",baseline="M1",metric="fz99_diff",block=20)
    items.append(point(name,r))
items.append(point("Validation-frozen selector",pick(eligible/"validation-frozen-selector.csv",filter="gjrGARCH",metric="fz99")))
items.append(point("Fixed skew Student-t",pick(eligible/"asymmetric-student-v1/paired-results.csv",reference="M1",metric="d99",block=20)))
forest(b,items,"99% challengers versus fixed","99% FZ0 difference")
export(f,"02-tail-models.png","Negative favors the challenger. Bars show 95% calendar-block intervals. Censored and direct/hybrid fits reduced to fixed tails.")

f,(a,b)=page("Updating volatility moved the 99% score",
             "104,666 matched stock-days · original Student-t shape held fixed in the main comparison",8.0)
def path(tag,label):
    return point(label,pick(factorial/"paired-calendar-intervals.csv",comparison=tag,metric="fz99",block=20))
items=[path("mean_only","Monthly mean only"),path("volatility_only","Monthly volatility only"),
       path("mean_and_volatility","Both updated"),
       point("Monthly shape only",pick(monthly/"paired-results.csv",mode="monthly_shape",metric="fz99",block=20)),
       point("Skew on monthly path",pick(monthly/"scale-skew-crosscheck.csv",comparison="skew_on_monthly_scale",block=20))]
forest(a,items,"Changing forecast components","99% FZ0 difference")
items=[point(label,pick(factorial/"historical-window-results.csv",comparison="volatility_only",
                       window=k,metric="fz99",block=20))
       for k,label in [("covid","COVID stress"),("tightening_2022","2022 tightening"),("outside_crisis","Other dates")]]
items.append(point("Nine-stock reserve¹",pd.read_csv(root/"reserve-pilot-v1/monthly-validation-v1/paired-results.csv").iloc[0]))
forest(b,items,"Historical and reserve checks","99% FZ0 difference")
export(f,"03-monthly-volatility.png","¹ Reserve updates volatility and mean. Skew comparison uses the monthly path’s symmetric benchmark. Other comparisons use frozen fixed tails.")

f,(a,b)=page("Better calibration still left too many breaches",
             "Observed exceedance rates, estimation reliability and the strongest robustness result")
cal=pd.read_csv(factorial/"calibration-block-intervals.csv")
axis(a,"99% breach rate","Share of realized returns below forecast VaR (%)")
a.axvline(1,color=gray,ls="--",lw=1.3)
for i,(method,label) in enumerate([("frozen","Frozen"),("volatility_only","Monthly volatility")]):
    r=cal[(cal.path==method)&(cal.metric=="hit99")&(cal.block==20)].iloc[0]
    lo,mid,hi=100*r.lower,100*r.estimate,100*r.upper
    a.errorbar(mid,i,xerr=[[mid-lo],[hi-mid]],fmt="o",color=[rust,teal][i],capsize=4,lw=2)
    a.text(mid,i+.17,f"{mid:.2f}%",ha="center",fontsize=11,fontweight="bold")
a.set_yticks([0,1],["Frozen","Monthly volatility"]);a.set_ylim(1.55,-.48);a.set_xlim(.8,2.55)
axis(b,"Short-window GJR fit success","Successful fits out of 61")
cover=pd.read_csv(eligible/"short-volatility-window-v1/fit-coverage.csv")
s=cover.groupby("window").success.sum()
b.barh([f"{n} sessions" for n in s.index],s.values,color=[rust,gray,teal],height=.5)
b.invert_yaxis();b.set_xlim(0,69)
for i,v in enumerate(s.values): b.text(v+1,i,str(v),va="center",fontweight="bold")
export(f,"04-calibration.png","Monthly volatility improved 99% FZ0 for 42 of 61 stocks. The pooled gain survived every single-stock and 20/40-session exclusion.")
