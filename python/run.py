from pathlib import Path
import concurrent.futures, os, subprocess, sys
ROOT=Path(".")
R=Path(os.environ.get("RSCRIPT","Rscript"))
jobs=[("synth",x) for x in "ABCDEF"]+[("real",x) for x in ("gjrGARCH","sGARCH","EWMA")]
def run(job):
    env=dict(os.environ,OMP_NUM_THREADS="1",OPENBLAS_NUM_THREADS="1",MKL_NUM_THREADS="1")
    if os.environ.get("DTS_R_LIB"): env["R_LIBS"]=os.environ["DTS_R_LIB"]
    env["TORCH_VERIFY_LOAD"]="FALSE"
    path=ROOT/"results"/("portfolio" if job[0]=="portfolio" else "core")/("-".join(job)+".log")
    with path.open("a",encoding="utf8") as log:
        try:
            entry=job[0]=="portfolio"
            cmd=[str(R),"--vanilla",str(ROOT/("R/portfolio.R" if entry else "R/run.R"))]
            p=subprocess.run(cmd+list(job[1:] if entry else job),stdout=log,
                stderr=subprocess.STDOUT,env=env,timeout=float(os.environ["DTS_TIMEOUT"]) if os.environ.get("DTS_TIMEOUT") else None)
            return job,p.returncode
        except subprocess.TimeoutExpired:
            return job,124
if __name__=="__main__":
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        selected=[j for j in jobs if j[0] in sys.argv[1:]] if len(sys.argv)>1 else jobs
        if "neural" in sys.argv: selected += [("neural",x) for x in ("gjrGARCH","sGARCH","EWMA")]
        if "synthetic-neural" in sys.argv:
            selected += [("synthetic-neural",r,str(s)) for r in "ABCDEF" for s in range(1101,1105)]
            selected += [("synthetic-neural","D",str(s),"EWMA") for s in range(1101,1105)]
        if "portfolio" in sys.argv: selected += [("portfolio",str(i)) for i in range(1,6)]
        futures=[pool.submit(run,j) for j in selected]
        outcome=[future.result() for future in concurrent.futures.as_completed(futures)]
    for job,status in outcome: print(*job,status)
    sys.exit(any(status for job,status in outcome))



