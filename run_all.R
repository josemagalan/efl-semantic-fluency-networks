# =============================================================================
# run_all.R — all R analyses, from the RIUBU deposit to the outputs/ tables
# Run from the repository root:  Rscript run_all.R
# Needs data/semantic_fluency.csv and the norm files in data/norms/ (data/README.md).
# =============================================================================
Sys.setenv(SEM2L_DATA = "data", SEM2L_NORMS = "data/norms", SEM2L_DERIVED = "data/derived",
           SEM2L_OUT = "outputs", SEM2L_REV = "R")
dir.create("outputs", showWarnings = FALSE); dir.create("data/derived", showWarnings = FALSE)
source("R/check_inputs.R")
for (s in c("00a_import_riubu.R", "00b_norm_inventory.R", "01_norms.R", "02_clean_corpus.R", "03_models.R")) {
  message("== ", s); source(file.path("R", s))
}
for (w in c("1", "2")) {
  Sys.setenv(SEM2L_WINDOW = w)
  message("== 04_networks.R window ", w); source("R/04_networks.R")
  message("== 06_overlap.R window ", w);  source("R/06_overlap.R")
}
Sys.setenv(SEM2L_WINDOW = "1")
message("== 05_robustness.R"); source("R/05_robustness.R")
message("== 07_communities.R"); source("R/07_communities.R")
writeLines(capture.output(sessionInfo()), "outputs/R_sessionInfo.txt")
message("All R analyses done.")
