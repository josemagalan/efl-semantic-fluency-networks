# check_inputs.R — check the input files (data/README.md).
# Required: the RIUBU responses (verified against the SHA-256 sum of the deposit)
# and data/manual_en_es.csv. The published norm files in data/norms/ are optional:
# when present they are verified and the norm values are extracted again
# (00b, 00c); when absent, the values in data/norms_used/ are used.
data_dir <- Sys.getenv("SEM2L_DATA", "data")
used_dir <- Sys.getenv("SEM2L_NORMS_USED", "data/norms_used")
riubu <- c("semantic_fluency.csv" = "6835a20d11a0ec8bb1e3f9654d3b5b12f90d0d8bf4dac1aae9c38067984239f4")
norms <- c(
  "norms/Alonso 2015 AoA.xlsx" = "d669bf36b4e33a5f1992b6f8109492f12dcf75ea7b3bd12fe5778433598e83e2",
  "norms/Moreno et al . 2014_Spanish norms 820 palabras for age of acquisition, concept familiarity.xls" = "7a56999daac827335e56e14619c88c4f85c3ee61fec39fc249cdc9e20eb65523",
  "norms/Scott 2019 The Glasgow Norms Ratings of 5,500 words on nine scales.xls" = "0b60e9736e3dc1f9f94d371566eba952db77dfb4ce932b25f5fffea11254bc2b",
  "norms/Izura norms.xlsx" = "5fb2128be61b12c713cf74823333f7c152ebe22af5924e5d9b9cdc21a2e072f8",
  "norms/mrc_1054/mrc2.dct" = "ffc9288129546723a9e7599e5fcf1eba0dbbb09e4da11a15030a9751c9d48782")
used <- c("alonso_aoa_frequency.csv", "moreno_norms.csv", "glasgow_aoa.csv", "norm_reference_stats.csv",
          "translation_candidates.csv", "word_norm_inventory_submitted.csv")

sha <- function(p) if (requireNamespace("digest", quietly = TRUE)) digest::digest(file = p, algo = "sha256") else NA
verify <- function(expected) {
  got <- vapply(file.path(data_dir, names(expected)), sha, character(1))
  bad <- !is.na(got) & got != expected
  if (any(bad)) warning("Files differ from those used for the paper:\n  ", paste(names(expected)[bad], collapse = "\n  "))
  !any(bad) && !all(is.na(got))
}

req <- c(file.path(data_dir, c(names(riubu), "manual_en_es.csv")))
if (any(!file.exists(req))) stop("Missing input files (see data/README.md):\n  ", paste(req[!file.exists(req)], collapse = "\n  "))
ok_riubu <- verify(riubu)

HAVE_NORMS <- all(file.exists(file.path(data_dir, names(norms))))
if (HAVE_NORMS) {
  ok_norms <- verify(norms)
  message("check_inputs.R: published norms found", if (ok_norms) " and verified", "; norm values will be extracted again (00b, 00c)")
} else {
  miss <- used[!file.exists(file.path(used_dir, used))]
  if (length(miss)) stop("Neither the published norms (data/norms/) nor the extracted values (data/norms_used/) are complete:\n  ",
                         paste(miss, collapse = "\n  "))
  message("check_inputs.R: published norms not found; using the extracted values in data/norms_used/")
}
if (ok_riubu) message("check_inputs.R: RIUBU responses verified")
