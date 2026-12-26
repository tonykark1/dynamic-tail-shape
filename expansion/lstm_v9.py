"""Expansion v9 (PROTOCOL-v9-lstm.md): converged, multi-seed, tuned pooled LSTM shape forecaster on the GPU.

    python expansion/lstm_v9.py YEAR [--configs all|m4] [--seeds-tune 2] [--seeds-final 10] [--max-epochs 200] [--tag final]

Reads expansion/v9-lstm/inputs/YEAR.* (written by lstm_v9_export.R) and writes expansion/v9-lstm/runs/YEAR/.
Model, loss, inputs, clipping, shrinkage and the M1 base offset are those of M4 (R/upstream/m8_lstm.R); only
training length, schedule, seeds, shuffling and the size grid change. Every run is checkpointed as one .npz so
the stage resumes.
"""
from __future__ import annotations

import argparse
import itertools
import json
import math
import os
import time
from pathlib import Path

import numpy as np
import torch
from torch import nn

ROOT = Path(os.environ.get("V9_ROOT", Path(__file__).resolve().parent / "v9-lstm"))
N_FIT_END = 750          # training targets end at session 750 (1-based), as in stage L
N_TRAIN = 1000           # validation targets are sessions 751..1000; test targets 1001..n
BATCH = 1024
LR = 0.003
SHRINK = 0.01
CLIP_GRAD = 5.0
PATIENCE = 15
PLATEAU = 5
SEEDS = list(range(9001, 9011))
GRID = [dict(hidden=h, lookback=l, layers=1) for h, l in itertools.product((8, 32, 64), (20, 60))]
GRID_FULL = [dict(hidden=h, lookback=l, layers=k) for h, l, k in itertools.product((8, 32, 64), (20, 60), (1, 2))]
LOG_PI = math.log(math.pi)
INPUTS = Path(os.environ.get("V9_INPUTS", ROOT / "inputs"))
LOSS = os.environ.get("V9_LOSS", "nll")   # v9-5: "fz" = FZ0 at 97.5% + 99% on standardised units
FZ_ALPHAS = (0.025, 0.01)


class PooledTailLSTM(nn.Module):
    def __init__(self, hidden: int, layers: int):
        super().__init__()
        self.rnn = nn.LSTM(1, hidden, num_layers=layers, batch_first=True)
        self.head = nn.Linear(hidden, 1)
        with torch.no_grad():
            self.head.weight.mul_(0.05)
            self.head.bias.zero_()

    def forward(self, x, base_eta):
        h = self.rnn(x)[0][:, -1, :]
        return 2.1 + 57.9 * torch.sigmoid(base_eta + self.head(h).squeeze(1))


def logpdf(z, nu):   # standardized Student-t, identical to lf() in R/shape.R
    h = nu - 2
    return torch.lgamma((nu + 1) / 2) - torch.lgamma(nu / 2) - 0.5 * (LOG_PI + torch.log(h)) - (nu + 1) / 2 * torch.log1p(z * z / h)


class TailTable:
    """VaR q and ES e of the unit-variance Student-t at FZ_ALPHAS on a fine grid in log(nu - 2), linearly
    interpolated so that FZ0 is differentiable in nu (torch has no Student-t quantile). Same formulas as tq() in
    expansion/calib.R and evaluate() in R/shape.R."""
    def __init__(self, device, n=4001):
        from scipy import stats
        self.u0, self.u1 = math.log(0.1), math.log(57.9)
        u = np.linspace(self.u0, self.u1, n); v = 2 + np.exp(u); k = np.sqrt((v - 2) / v)
        self.du = (self.u1 - self.u0) / (n - 1)
        tabs = []
        for a in FZ_ALPHAS:
            t = stats.t.ppf(a, v)
            tabs.append((t * k, -((v + t * t) / (v - 1)) * stats.t.pdf(t, v) / a * k))
        self.q = [torch.tensor(q, dtype=torch.float32, device=device) for q, _ in tabs]
        self.e = [torch.tensor(e, dtype=torch.float32, device=device) for _, e in tabs]

    def __call__(self, z, nu):   # per-observation sum of FZ0 at each alpha
        n = self.q[0].shape[0]
        x = ((torch.log(nu - 2) - self.u0) / self.du).clamp(0, n - 1)
        i = x.floor().long().clamp(max=n - 2); w = x - i   # float32 rounding can put x at n - 1 exactly
        out = torch.zeros_like(z)
        for a, q, e in zip(FZ_ALPHAS, self.q, self.e):
            qq = q[i] * (1 - w) + q[i + 1] * w; ee = e[i] * (1 - w) + e[i + 1] * w
            out = out + torch.relu(qq - z) / (-a * ee) + qq / ee + torch.log(-ee) - 1
        return out


TAIL = None


def objective(z, nu):
    """Per-observation training/validation loss, lower is better."""
    return TAIL(z, nu) if LOSS == "fz" else -logpdf(z, nu)


def load(year: int, device):
    meta = json.loads((INPUTS / f"{year}.json").read_text())
    n, s = meta["n"], meta["stocks"]
    z = np.fromfile(INPUTS / f"{year}.z.bin", dtype="<f8").reshape((s, n)).T   # R column-major
    base = np.fromfile(INPUTS / f"{year}.base.bin", dtype="<f8")
    if base.shape == (n * s,):   # v9-4: time-varying GAS base, sessions x stocks (R column-major)
        base = base.reshape((s, n)).T
    assert np.isfinite(z).all() and np.isfinite(base).all() and base.shape in ((s,), (n, s))
    zt = torch.tensor(z, dtype=torch.float32, device=device)
    bt = torch.tensor(base, dtype=torch.float32, device=device)
    eta = torch.logit(((bt - 2.1) / 57.9).clamp(1e-6, 1 - 1e-6))
    return meta, zt, bt, eta


def at(t, r, c):
    """Base value for target (row r, stock c): per-stock vector (M1 base) or sessions x stocks matrix (GAS base)."""
    return t[r, c] if t.dim() == 2 else t[c]


def index(first: int, last: int, stocks: int, device):
    """1-based target sessions first..last for every stock, date-major (as m8_sequences)."""
    d = torch.arange(first, last + 1, device=device).repeat_interleave(stocks)
    k = torch.arange(stocks, device=device).repeat(last - first + 1)
    return d - 1, k   # 0-based target row, stock column


def batch_x(z, rows, cols, lookback):
    off = torch.arange(-lookback, 0, device=z.device)
    return z[rows[:, None] + off[None, :], cols[:, None]].clamp(-8, 8).unsqueeze(2)


@torch.no_grad()
def predict(model, z, eta, rows, cols, lookback, bs=16384):
    model.eval()
    out = torch.empty(rows.shape[0], device=z.device)
    for i in range(0, rows.shape[0], bs):
        r, c = rows[i:i + bs], cols[i:i + bs]
        out[i:i + bs] = model(batch_x(z, r, c, lookback), at(eta, r, c))
    return out


def train_one(z, base, eta, cfg, seed, max_epochs, device):
    stocks = z.shape[1]
    L = cfg["lookback"]
    tr_r, tr_c = index(L + 1, N_FIT_END, stocks, device)
    va_r, va_c = index(N_FIT_END + 1, N_TRAIN, stocks, device)
    te_r, te_c = index(N_TRAIN + 1, z.shape[0], stocks, device)
    torch.manual_seed(seed)
    gen = torch.Generator(device=device).manual_seed(seed)
    model = PooledTailLSTM(cfg["hidden"], cfg["layers"]).to(device)
    opt = torch.optim.Adam(model.parameters(), lr=LR)
    sched = torch.optim.lr_scheduler.ReduceLROnPlateau(opt, factor=0.5, patience=PLATEAU)
    yv = z[va_r, va_c]
    hist, best, best_state, best_epoch = [], math.inf, None, 0
    t0 = time.time()
    for epoch in range(1, max_epochs + 1):
        model.train()
        perm = torch.randperm(tr_r.shape[0], device=device, generator=gen)
        tot = torch.zeros((), device=device)
        for i in range(0, perm.shape[0], BATCH):
            ix = perm[i:i + BATCH]
            r, c = tr_r[ix], tr_c[ix]
            nu = model(batch_x(z, r, c, L), at(eta, r, c))
            loss = objective(z[r, c], nu).mean() + SHRINK * (torch.log(nu - 2) - torch.log(at(base, r, c) - 2)).pow(2).mean()
            opt.zero_grad(set_to_none=True)
            loss.backward()
            nn.utils.clip_grad_norm_(model.parameters(), CLIP_GRAD)
            opt.step()
            tot += loss.detach() * ix.shape[0]
        train_loss = (tot / perm.shape[0]).item()
        vnll = objective(yv, predict(model, z, eta, va_r, va_c, L)).mean().item()
        if not (math.isfinite(train_loss) and math.isfinite(vnll)):
            raise FloatingPointError(f"nonfinite loss at epoch {epoch}")
        hist.append((epoch, train_loss, vnll, opt.param_groups[0]["lr"]))
        if vnll < best:
            best, best_epoch = vnll, epoch
            best_state = {k: v.detach().clone() for k, v in model.state_dict().items()}
        sched.step(vnll)
        if epoch - best_epoch >= PATIENCE:
            break
    model.load_state_dict(best_state)
    nu_test = predict(model, z, eta, te_r, te_c, L).double().cpu().numpy()
    return dict(nu_test=nu_test, history=np.array(hist), best=best, best_epoch=best_epoch,
                epochs=len(hist), capped=best_epoch == max_epochs, seconds=time.time() - t0)


def run_path(year, cfg, seed):
    return ROOT / "runs" / str(year) / f"h{cfg['hidden']}-l{cfg['lookback']}-k{cfg['layers']}-s{seed}.npz"


def get_run(year, z, base, eta, cfg, seed, max_epochs, device):
    p = run_path(year, cfg, seed)
    if p.exists():
        return dict(np.load(p))
    r = train_one(z, base, eta, cfg, seed, max_epochs, device)
    p.parent.mkdir(parents=True, exist_ok=True)
    tmp = p.with_suffix(".partial.npz")
    np.savez(tmp, **{k: np.asarray(v) for k, v in r.items()}, **{k: np.asarray(v) for k, v in cfg.items()}, seed=seed)
    os.replace(tmp, p)
    print(f"{year} {p.stem} best_epoch {r['best_epoch']}/{r['epochs']} val {r['best']:.6f} {r['seconds']:.0f}s", flush=True)
    return dict(np.load(p))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("year", type=int)
    ap.add_argument("--configs", default="all")
    ap.add_argument("--seeds-tune", type=int, default=2)
    ap.add_argument("--seeds-final", type=int, default=10)
    ap.add_argument("--max-epochs", type=int, default=200)
    ap.add_argument("--tag", default="final")
    ap.add_argument("--config-from", default="", help="v9-5: take the chosen config from this run's final/YEAR.json")
    a = ap.parse_args()
    device = torch.device("cuda")
    torch.backends.cudnn.benchmark = False
    global TAIL
    if LOSS == "fz":
        TAIL = TailTable(device)
    meta, z, base, eta = load(a.year, device)
    grid = {"all": GRID, "full": GRID_FULL, "m4": [dict(hidden=8, lookback=20, layers=1)]}[a.configs]
    if a.config_from:
        grid = [json.loads((Path(a.config_from) / "final" / f"{a.year}.json").read_text())["chosen"]]
        a.seeds_tune = 0
    t0 = time.time()
    tune = {}
    for cfg in grid if a.seeds_tune else []:
        runs = [get_run(a.year, z, base, eta, cfg, s, a.max_epochs, device) for s in SEEDS[:a.seeds_tune]]
        tune[json.dumps(cfg)] = float(np.mean([float(r["best"]) for r in runs]))
    chosen = json.loads(min(tune, key=tune.get)) if tune else grid[0]
    final = [get_run(a.year, z, base, eta, chosen, s, a.max_epochs, device) for s in SEEDS[:a.seeds_final]]
    nus = np.stack([r["nu_test"] for r in final])
    out = ROOT / a.tag / f"{a.year}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    np.stack([nus.mean(0)] + list(nus)).astype("<f8").tofile(ROOT / a.tag / f"{a.year}.nu.bin")
    summary = dict(year=a.year, stocks=meta["stocks"], n=meta["n"], chosen=chosen, tune_val_nll=tune,
                   final_seeds=SEEDS[:a.seeds_final], final_best_epoch=[int(r["best_epoch"]) for r in final],
                   final_capped=[bool(r["capped"]) for r in final], final_val=[float(r["best"]) for r in final],
                   seconds=time.time() - t0)
    tmp = out.with_suffix(".partial")
    tmp.write_text(json.dumps(summary, indent=1))
    os.replace(tmp, out)
    print(f"{a.year} chosen {chosen} done {time.time() - t0:.0f}s", flush=True)


if __name__ == "__main__":
    main()
