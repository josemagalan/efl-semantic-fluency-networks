# L1–L2 semantic fluency networks in Spanish EFL children: analysis code

[![R ≥ 4.3](https://img.shields.io/badge/R-%E2%89%A5%204.3-276DC3?logo=r&logoColor=white)](https://www.r-project.org/)
[![Python ≥ 3.10](https://img.shields.io/badge/Python-%E2%89%A5%203.10-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![Node.js ≥ 18](https://img.shields.io/badge/Node.js-%E2%89%A5%2018-5FA04E?logo=nodedotjs&logoColor=white)](https://nodejs.org/)
[![Code licence: MIT](https://img.shields.io/badge/code%20licence-MIT-yellow)](LICENSE)
[![Data DOI](https://img.shields.io/badge/data%20DOI-10.71486%2Fnf65--z469-blue)](https://doi.org/10.71486/nf65-z469)
[![Data licence: CC BY 4.0](https://img.shields.io/badge/data%20licence-CC%20BY%204.0-lightgrey)](https://creativecommons.org/licenses/by/4.0/)

Analysis code for

> Suárez-Coalla, P., Esteban Saster, C., Pérez-Litago, U., & Galán, J. M. *Spanish children's L2
> semantic fluency reveals restricted lexical-semantic exploration and L1-based conceptual
> anchoring.* Manuscript submitted for publication.

The code goes from the deposited responses to every table and figure of the
paper and its Supplementary Material. The data are 192 Spanish children in
grades 4–6 who did semantic fluency tasks (animals, fruits and vegetables, body
parts, clothing) in Spanish (L1) and English (L2, foreign language).

## Data

The responses (724 tasks, 9,070 written responses in production order) are
deposited in RIUBU, the institutional repository of the Universidad de Burgos,
under a CC BY 4.0 licence:

> Suárez-Coalla, P., Pérez-Litago, U., García Castro, L., Esteban Saster, C., & Galán, J. M. (2026).
> *Semantic fluency responses in Spanish (L1) and English (L2) from Spanish primary-school
> children* [Dataset]. Universidad de Burgos. https://doi.org/10.71486/nf65-z469

The values from published norms that the analysis uses (age of acquisition,
frequency, familiarity, typicality and translation pairs) are included in
`data/norms_used/`, extracted from the original norms by
`R/00c_extract_norms.R`; [`data/README.md`](data/README.md) gives their sources.

## Reproduce

1. Download `semantic_fluency.csv` from RIUBU (https://doi.org/10.71486/nf65-z469)
   into `data/`. The published norms are optional (see
   [`data/README.md`](data/README.md)).
2. From the repository root:

   ```bash
   bash run_all.sh
   ```

   Outputs go to `outputs/` and `figures/`; the Supplementary
   Material is written to `outputs/Lexical_NETWORK_L1_L2_Supplementary_R1.docx`.

Seeds are fixed in each script that resamples (`04`, `05`, `07`). Running
`Rscript run_all.R` alone produces all tables as CSV files.

### Software

R ≥ 4.3 with tidyverse, readxl, janitor, stringi, lme4, emmeans, parameters,
igraph (and digest, optional, to verify input checksums); Python ≥ 3.10 with
pandas, numpy, scipy, matplotlib, networkx; Node.js ≥ 18 with the `docx`
package (only for the Supplementary .docx). The exact versions used for the
paper are in `outputs/R_sessionInfo.txt` and `requirements.txt`.

## Pipeline

| Step | Script | What it does |
|---|---|---|
| 0a | `R/00a_import_riubu.R` | Splits each task's response sequence into one response per row, in production order |
| 0b | `R/00b_norm_inventory.R` | Word-level norm inventory and English → Spanish translation candidates |
| 0c | `R/00c_extract_norms.R` | Extracts the norm values used into `data/norms_used/` (0b and 0c run only when the published norms are present) |
| 1 | `R/01_norms.R` | Maps every response to one Spanish concept and assigns its norms (primary coding and sensitivity codings S1, S2) |
| 2 | `R/02_clean_corpus.R` | Removes within-task repetitions and English responses that are not category members or not words |
| 3 | `R/03_models.R` | Mixed-effects models: productivity, serial position × AoA, lexical properties |
| 4 | `R/04_networks.R` | Transition networks (adjacent and window-2), identical-node-set networks, null models, accumulation curves |
| 5 | `R/05_robustness.R` | Transition-matched and child-matched resampling (1,000 iterations) |
| 6 | `R/06_overlap.R` | Cross-language concept overlap; L1 centrality as predictor of L2 production, with a sensitivity analysis controlling for L1 lexical availability |
| 7 | `R/07_communities.R` | Louvain communities, Guimerà–Amaral roles, thematic maps, continuity across grades and languages |
| – | `python/build_supp_tables.py` | Supplementary Tables S1–S19 → `outputs/supp_tables/tables.json` |
| – | `python/figures_main.py`, `figures_code.py`, `figure_thematic_map.py` | Figures |
| – | `supplementary/build_supplementary.js` | Supplementary Material (.docx) |

`R/00_functions.R` holds the shared network functions. `data/manual_en_es.csv`
is the authors' dictionary of English → Spanish equivalents for words not
listed in the published translation pairs, with the responses judged not to be
category members.

## Where each result comes from

| In the paper | Produced by | From |
|---|---|---|
| Figure 1 (productivity) | `python/figures_main.py` | `03_models.R` |
| Figure 2 (serial position × AoA) | `python/figures_main.py` | `03_models.R` |
| Figure 3 (networks, grade 5, animals) | `python/figures_code.py` | `02`, `04` |
| Figure 4 (size control) | `python/figures_main.py` | `04`, `05` |
| Figure 5 (cross-language overlap) | `python/figures_main.py` | `06_overlap.R` |
| Tables S1–S2 (norms, coverage) | `python/build_supp_tables.py` | `01_norms.R` |
| Table S3 (corpus preparation) | 〃 | `02_clean_corpus.R` |
| Tables S4–S9 (models) | 〃 | `03_models.R` |
| Table S10 (resampling) | 〃 | `05_robustness.R` |
| Tables S11–S14 (identical nodes, null models, size, window-2) | 〃 | `04_networks.R` |
| Tables S15–S16 (overlap, centrality) | 〃 | `06_overlap.R` |
| Tables S17–S19 (communities) | 〃 | `07_communities.R` |
| Figures S1–S2 (accumulation curves, all networks) | `python/figures_code.py` | `04`, `02` |
| Figure S3 (thematic maps) | `python/figure_thematic_map.py` | `07_communities.R` |

Aggregated outputs (`outputs/*.csv`, `outputs/supp_tables/tables.json`) and the
figures are committed so that results can be inspected without running the
code; response-level files are regenerated from the deposit and not committed.

## Licence and citation

Code: MIT (see `LICENSE`). Data: CC BY 4.0, in RIUBU (https://doi.org/10.71486/nf65-z469). Please cite the
article and the dataset; `CITATION.cff` has the details.
