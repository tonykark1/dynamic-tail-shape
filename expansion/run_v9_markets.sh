#!/usr/bin/env bash
# Expansion v9-2 / v9-6: export and run a v9 design for each non-US market (PROTOCOL-v9-lstm.md).
#   bash expansion/run_v9_markets.sh export|train     (run from the repository root)
# VARIANT selects the design:
#   base (default)  v9-2 M4E, M1 base, expansion/v9-lstm/markets/<code>
#   gas             v9-6 M4G, GAS base (V9_BASE=gas), expansion/v9-lstm/markets-gas/<code>
#   fz              v9-6 M4F, FZ0 loss, inputs and sizes from markets-gas, expansion/v9-lstm/markets-fz/<code>
set -u
PY=${PY:-python}
RS=${RS:-"/c/Program Files/R/R-4.6.1/bin/Rscript"}
VARIANT=${VARIANT:-base}
MARKETS=${MARKETS:-"intl-v1/uk intl-v1/de intl-v1/fr intl-v1/jp intl-v1/ch intl-v1/se intl-v1/it intl-v1/nl intl-v1/es intl-v1/gr intl-v1/au intl-v1/hk v7-markets/ca v7-markets/in v7-markets/kr v7-markets/br"}
dir=$([ "$VARIANT" = base ] && echo markets || echo "markets-$VARIANT")
for m in $MARKETS; do
  code=${m##*/}; root=expansion/v9-lstm/$dir/$code
  if [ "$1" = export ]; then
    [ "$VARIANT" = fz ] && continue   # fz reuses the markets-gas inputs
    [ -d $root/inputs ] && continue
    base=$([ "$VARIANT" = gas ] && echo gas || echo "")
    V9_BASE=$base EXP_OUT=expansion/$m V9_ROOT=$root "$RS" --vanilla expansion/lstm_v9_export.R > /dev/null || echo "export failed $m"
    echo "exported $m $(ls $root/inputs/*.json | wc -l) years"
  elif [ "$VARIANT" = fz ]; then
    g=expansion/v9-lstm/markets-gas/$code
    V9_LOSS=fz V9_ROOT=$root V9_INPUTS=$g/inputs V9_CONFIG_FROM=$g "$PY" expansion/run_v9.py fz ${WORKERS:-2} || echo "train failures $m"
  else
    V9_ROOT=$root "$PY" expansion/run_v9.py primary ${WORKERS:-2} || echo "train failures $m"
  fi
done
