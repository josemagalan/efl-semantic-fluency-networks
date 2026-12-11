#!/usr/bin/env bash
# Reproduce every table, figure and the Supplementary Material from the RIUBU deposit.
# Run from the repository root:  bash run_all.sh
set -euo pipefail
Rscript run_all.R
python python/build_supp_tables.py      # outputs/supp_tables/tables.json (Supplementary Tables S1-S19)
python python/figures_code.py           # Figure 3, Supplementary Figures S1-S2
python python/figure_thematic_map.py    # Supplementary Figure S3
python python/figures_main.py           # Figures 1, 2, 4, 5
node supplementary/build_supplementary.js   # outputs/Lexical_NETWORK_L1_L2_Supplementary_R1.docx
