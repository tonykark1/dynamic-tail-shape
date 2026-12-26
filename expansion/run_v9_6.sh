#!/usr/bin/env bash
# v9-6 overnight chain (PROTOCOL-v9-lstm.md): M4G in all markets, then M4F, then per-market and pooled reports.
#   bash expansion/run_v9_6.sh     (run from the repository root)
set -u
RS=${RS:-"/c/Program Files/R/R-4.6.1/bin/Rscript"}
export OMP_NUM_THREADS=2 MKL_NUM_THREADS=2 WORKERS=${WORKERS:-2}
echo "$(date +%T) M4G train"; VARIANT=gas bash expansion/run_v9_markets.sh train
echo "$(date +%T) M4F train"; VARIANT=fz bash expansion/run_v9_markets.sh train
for v in gas fz; do
  echo "$(date +%T) report $v"; V9_MARKETS=expansion/v9-lstm/markets-$v "$RS" --vanilla expansion/report_v9_markets.R > /dev/null || echo "report failed $v"
done
echo "$(date +%T) done"
