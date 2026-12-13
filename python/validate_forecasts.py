import hashlib
import json
from pathlib import Path
import numpy as np
import pandas as pd
from scipy.special import stdtr
from scipy.stats import norm,t
p=Path("results/core")
r=pd.read_csv(p/"forecasts.csv.gz",low_memory=False)
assert len(r)==1627500 and not r.duplicated(["job","asset","i","model"]).any()
assert (r.sigma>0).all()
normal=r.model=="M0"
valid=r.model!="M6"
f=r[valid&~normal]
z=(f.realized-f.mu)/f.sigma*np.sqrt(f.nu/(f.nu-2))
pit=stdtr(f.nu,z)
ld=t.logpdf(z,f.nu)+.5*np.log(f.nu/(f.nu-2))-np.log(f.sigma)
err=float(abs(pit-f.pit).max())
assert err<2e-11 and abs(ld-f.log_density).max()<2e-9
for tail,a in [("99",.01),("975",.025)]:
    q,e=r["q"+tail],r["e"+tail]
    fz=np.maximum(q-r.realized,0)/(-a*e)+q/e+np.log(-e)-1
    assert (e<=q).all() and (e<0).all() and np.allclose(fz,r["fz"+tail],atol=2e-9)
    assert np.array_equal(r.realized<=q,r["hit"+tail])
assert r.query("job=='real-gjrGARCH' and split=='test'").date.nunique()==1724
common=r.query("job.str.startswith('real-')",engine="python")
for _,g in common.groupby("job"):
    unique=g.groupby(["date","asset"])[["sigma","mu","realized"]]
    assert (unique.max()-unique.min()).abs().max().max()<1e-12
result={"forecast_rows":len(r),"max_pit_difference":err,"max_log_density_difference":float(abs(ld-f.log_density).max()),
        "common_scale":True,"matched_FZ0":True}
(p/"independent-forecast-checks.json").write_text(json.dumps(result,indent=2))
print(result)
