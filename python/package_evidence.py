from pathlib import Path
import csv, hashlib, json
root=Path("."); res=root/"results"/"portfolio"
def csvrows(name):
    with (res/(name+".csv")).open(encoding="utf8") as file:
        return list(csv.DictReader(file))
f=csvrows("portfolio-forecasts"); p=csvrows("portfolio-paired-summary")
dates={r["date"] for r in f}
n=len(dates)
assert len(f)==n*2*2*6 and all(r["draws"]=="320000" for r in f)
failure=sum(r["pass"]=="FALSE" for r in f)
pf=sum(r["paired_pass"]=="FALSE" for r in p)
lines=["# Shared-dependence portfolio precision pilot","",
f"{n} of 20 predeclared dates have two verified seed banks, with 320,000 draws per bank. "
f"{failure} of {len(f)} individual model/date/level/bank precision records missed a gate. "
f"{pf} of {len(p)} paired mean FZ0 precision checks missed 0.005.","",
"| Tail | Seed bank | GAS minus fixed FZ0 | Paired simulation SE | MC gate |",
"|---|---:|---:|---:|---|"]
for r in sorted((x for x in p if x["model"]=="M3"),key=lambda x:(float(x["alpha"]),x["bank"])):
    lines.append(f"| {100*(1-float(r['alpha'])):g}% | {r['bank']} | {float(r['mean_diff']):+.6f} | {float(r['paired_mean_SE']):.6f} | {r['paired_pass']} |")
lines+=["","The Gaussian copula correlation fit is frozen at the end of validation and shared across marginal forecasts. "
"Date-specific draws are common across models, with independent banks. Positive FZ0 differences favor fixed Student-t. "
"Portfolio score comparisons are descriptive. This grid is too small for a portfolio ranking and is distinct from the frozen decade copula study."]
(root/"docs"/"portfolio_results.md").write_text("\n".join(lines)+"\n",encoding="utf8")

manifest={}
results=root/"results"
for path in [root/"data"/"prices-decade-panel.csv",*sorted((root/"R").rglob("*.R")),*sorted((root/"python").rglob("*.py")),
             *sorted(x for sub in ("core","portfolio") for x in (results/sub).iterdir() if x.suffix in {".csv",".png",".gz",".json"})]:
    with path.open("rb") as file: manifest[path.as_posix()]=hashlib.file_digest(file,"sha256").hexdigest()
(results/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf8")
print("Portfolio reported dates",n,"issued risk misses",failure,"paired misses",pf)
