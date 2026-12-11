# check_inputs.R — verify that the input files are present and identical to
# those used for the paper (SHA-256 sums in data/README.md). Missing files stop
# the run; a different sum only warns.
expected <- c(
  "semantic_fluency.csv" = "6835a20d11a0ec8bb1e3f9654d3b5b12f90d0d8bf4dac1aae9c38067984239f4",
  "norms/Alonso 2015 AoA.xlsx" = "d669bf36b4e33a5f1992b6f8109492f12dcf75ea7b3bd12fe5778433598e83e2",
  "norms/Moreno et al . 2014_Spanish norms 820 palabras for age of acquisition, concept familiarity.xls" = "7a56999daac827335e56e14619c88c4f85c3ee61fec39fc249cdc9e20eb65523",
  "norms/Scott 2019 The Glasgow Norms Ratings of 5,500 words on nine scales.xls" = "0b60e9736e3dc1f9f94d371566eba952db77dfb4ce932b25f5fffea11254bc2b",
  "norms/Izura norms.xlsx" = "5fb2128be61b12c713cf74823333f7c152ebe22af5924e5d9b9cdc21a2e072f8",
  "norms/mrc_1054/mrc2.dct" = "ffc9288129546723a9e7599e5fcf1eba0dbbb09e4da11a15030a9751c9d48782",
  "manual_en_es.csv" = NA)
paths <- file.path(Sys.getenv("SEM2L_DATA", "data"), names(expected))
missing <- names(expected)[!file.exists(paths)]
if (length(missing)) stop("Missing input files (see data/README.md):\n  ", paste(missing, collapse = "\n  "))
sha <- function(p) if (requireNamespace("digest", quietly = TRUE)) digest::digest(file = p, algo = "sha256") else NA
got <- vapply(paths, sha, character(1))
bad <- !is.na(expected) & !is.na(got) & got != expected
if (any(bad)) warning("Input files differ from those used for the paper:\n  ", paste(names(expected)[bad], collapse = "\n  "))
if (all(is.na(got))) message("check_inputs.R: files present (install 'digest' to verify SHA-256 sums)") else
  message("check_inputs.R: all input files present", if (!any(bad)) " and verified" else "")
