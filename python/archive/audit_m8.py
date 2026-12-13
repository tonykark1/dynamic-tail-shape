import csv
import hashlib
from collections import defaultdict
from pathlib import Path
import numpy as np
from scipy.special import stdtr
from scipy.stats import t
p=Path("D:/\u03a3\u03c7\u03bf\u03bb\u03b7/idk/tailrisk-milestone/results/milestone8/marginal-test-forecasts.csv")
rows=list(csv.DictReader(p.open()))
counts=defaultdict(set); values=defaultdict(list); error=0.
for r in rows:
    v=float(r["nu"]); sigma=float(r["sigma"])
    scaled=(float(r["realized"])-float(r["mu"]))/sigma*np.sqrt(v/(v-2))
    error=max(error,abs(float(r["PIT"])-stdtr(v,scaled)))
    assert r["parameter_fit_end"]<=r["origin"]<r["target"] and r["selection_end"]<=r["origin"]
    counts[r["regime"],r["model"]].add(r["target"])
    values[r["regime"],r["model"]].append(t.logpdf(scaled,v)+.5*np.log(v/(v-2))-np.log(sigma))
assert len(rows)==6000 and max(map(len,counts.values()))==min(map(len,counts.values()))==100 and error<2e-12
for k in sorted(values):
    reference=np.mean(values[k[0],"constant"])
    print(k,len(values[k]),f"log-score difference {np.mean(values[k])-reference:+.9f}")
print("All 6,000 saved PITs and publication chronology verified. Max PIT difference",error)
print("Source SHA256",hashlib.sha256(p.read_bytes()).hexdigest())
