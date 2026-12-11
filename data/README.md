# Data

Only the responses have to be downloaded. The norm values the analysis uses are
included in `data/norms_used/`; the full published norms are optional and are
needed only to extract those values again.

```
data/
├── semantic_fluency.csv          # download: RIUBU deposit (responses)
├── manual_en_es.csv              # included: authors' English → Spanish equivalents
├── norms_used/                   # included: norm values used, extracted by R/00c_extract_norms.R
└── norms/                        # optional: the published norm files
    ├── Alonso 2015 AoA.xlsx
    ├── Moreno et al . 2014_Spanish norms 820 palabras for age of acquisition, concept familiarity.xls
    ├── Scott 2019 The Glasgow Norms Ratings of 5,500 words on nine scales.xls
    ├── Izura norms.xlsx
    └── mrc_1054/mrc2.dct
```

`R/check_inputs.R` verifies the SHA-256 sum of the responses and, when present,
of the norm files. With the norm files in place, `run_all.R` extracts the values
again (`00b`, `00c`) and overwrites `data/norms_used/`; without them it uses the
included values. Both routes give identical results.

## Responses (RIUBU)

`semantic_fluency.csv`: one row per child × language × category task (724 tasks,
192 children, grades 4–6), responses in production order in `response_sequence`.
Deposited in RIUBU, the institutional repository of the Universidad de Burgos,
under CC BY 4.0. The deposit's `codebook.csv` describes the columns.

> Suárez-Coalla, P., Pérez-Litago, U., García Castro, L., Esteban Saster, C., & Galán, J. M. (2026).
> *Semantic fluency responses in Spanish (L1) and English (L2) from Spanish primary-school
> children* [Dataset]. Universidad de Burgos. https://doi.org/10.71486/nf65-z469

## Published norms (optional)

| File | Source | Used for |
|---|---|---|
| `Alonso 2015 AoA.xlsx` | Alonso, Fernández & Díez (2015), *Behavior Research Methods*, 47, 268–274, [10.3758/s13428-014-0454-2](https://doi.org/10.3758/s13428-014-0454-2), supplementary material | AoA (primary); SUBTLEX-ESP log frequency (as given in this file) |
| `Moreno et al . 2014_….xls` | Moreno-Martínez, Montoro & Rodríguez-Rojo (2014), *Behavior Research Methods*, 46, 1088–1097, [10.3758/s13428-013-0435-x](https://doi.org/10.3758/s13428-013-0435-x), supplementary material | familiarity, typicality, AoA (sensitivity S1), translation pairs |
| `Scott 2019 The Glasgow Norms ….xls` | Scott, Keitel, Becirspahic, Yao & Sereno (2019), *Behavior Research Methods*, 51, 1258–1270, [10.3758/s13428-018-1099-3](https://doi.org/10.3758/s13428-018-1099-3), supplementary material | English AoA (sensitivity S2) |
| `Izura norms.xlsx` | Izura, Hernández-Muñoz & Ellis (2005), *Behavior Research Methods*, 37, 385–397, [10.3758/BF03192708](https://doi.org/10.3758/BF03192708), archived norms saved as .xlsx | translation pairs; AoA coding of the original submission |
| `mrc_1054/mrc2.dct` | MRC Psycholinguistic Database (Coltheart, 1981; Wilson, 1988), Oxford Text Archive resource 1054 (`1054.zip`) | AoA coding of the original submission |

## SHA-256

```
6835a20d11a0ec8bb1e3f9654d3b5b12f90d0d8bf4dac1aae9c38067984239f4  semantic_fluency.csv
d669bf36b4e33a5f1992b6f8109492f12dcf75ea7b3bd12fe5778433598e83e2  norms/Alonso 2015 AoA.xlsx
7a56999daac827335e56e14619c88c4f85c3ee61fec39fc249cdc9e20eb65523  norms/Moreno et al . 2014_Spanish norms 820 palabras for age of acquisition, concept familiarity.xls
0b60e9736e3dc1f9f94d371566eba952db77dfb4ce932b25f5fffea11254bc2b  norms/Scott 2019 The Glasgow Norms Ratings of 5,500 words on nine scales.xls
5fb2128be61b12c713cf74823333f7c152ebe22af5924e5d9b9cdc21a2e072f8  norms/Izura norms.xlsx
ffc9288129546723a9e7599e5fcf1eba0dbbb09e4da11a15030a9751c9d48782  norms/mrc_1054/mrc2.dct
```

A file with a different sum (for instance, an Excel file re-saved by hand) may
still work, but the results are only guaranteed for these exact files.
`data/derived/` is created by the pipeline.

## Norm values included (`norms_used/`)

Only the entries that the analysis looks up are included, not the published
norms: the Spanish lemmas of the responses, of their translation candidates and
of the authors' equivalents (with and without a final *-s*/*-es*), and the
English responses. They remain the work of their authors; please cite the
original norms when using them.

| File | Content | Source |
|---|---|---|
| `alonso_aoa_frequency.csv` | AoA (years) and SUBTLEX-ESP log frequency of 360 Spanish lemmas | Alonso et al. (2015); Cuetos et al. (2011) |
| `moreno_norms.csv` | AoA (1–7), familiarity and typicality (1–5) of 252 Spanish lemmas, averaged over the norm's entries for each lemma | Moreno-Martínez et al. (2014) |
| `glasgow_aoa.csv` | AoA (1–7) of 160 English words | Scott et al. (2019) |
| `norm_reference_stats.csv` | Mean and SD of the full Alonso and Glasgow AoA norms (z-scores of sensitivity coding S2) | Alonso et al. (2015); Scott et al. (2019) |
| `translation_candidates.csv` | Spanish translation candidates of each English response | translation pairs of Moreno-Martínez et al. (2014) and Izura et al. (2005) |
| `word_norm_inventory_submitted.csv` | AoA coding of the original submission (mixed sources and scales) and whether each word is listed in the category norms | Moreno-Martínez et al. (2014), Izura et al. (2005), Alonso et al. (2015), Scott et al. (2019), MRC database |

Cuetos, F., Glez-Nosti, M., Barbón, A., & Brysbaert, M. (2011). SUBTLEX-ESP:
Spanish word frequencies based on film subtitles. *Psicológica*, 32, 133–143.
