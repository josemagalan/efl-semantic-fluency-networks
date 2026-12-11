# =============================================================================
# 00c_extract_norms.R — the norm values this study uses, from the published norms
# -----------------------------------------------------------------------------
# Runs only when the published norm files are in data/norms/ (data/README.md).
# Writes to data/norms_used/ the values that the analysis needs, and nothing
# else, so that the rest of the pipeline runs without the full norm files:
#   alonso_aoa_frequency.csv  Alonso et al. (2015): AoA (years) and SUBTLEX-ESP
#                             log frequency, for the Spanish lemmas looked up
#   moreno_norms.csv          Moreno-Martínez et al. (2014): AoA, familiarity,
#                             typicality, for the same lemmas
#   glasgow_aoa.csv           Scott et al. (2019), Glasgow Norms: AoA, for the
#                             English responses
#   norm_reference_stats.csv  mean and SD of the FULL Alonso and Glasgow AoA
#                             norms (used to z-score them in sensitivity S2)
#   translation_candidates.csv  English -> Spanish candidates from the
#                             translation pairs of Moreno et al. and Izura et al.
#   word_norm_inventory_submitted.csv  AoA coding of the original submission
#                             and whether a word is listed in the category norms
# The lemmas kept are every form the concept map can look up: each Spanish
# response, translation candidate and dictionary equivalent, and the same form
# without a final -s or -es. 01_norms.R therefore gives the same result from
# these files as from the full norms.
# =============================================================================
suppressMessages({library(tidyverse); library(readxl)})

data_dir    <- Sys.getenv("SEM2L_DATA", "data")
norm_dir    <- Sys.getenv("SEM2L_NORMS", "data/norms")
derived_dir <- Sys.getenv("SEM2L_DERIVED", "data/derived")
used_dir    <- Sys.getenv("SEM2L_NORMS_USED", "data/norms_used")
dir.create(used_dir, recursive = TRUE, showWarnings = FALSE)

normalize_text <- function(x) {
  x |> stringi::stri_trans_general("Latin-ASCII") |> str_to_lower() |> str_squish()
}

resp <- read_csv(file.path(derived_dir, "responses_long_one_word_per_row.csv"), show_col_types = FALSE) |>
  mutate(word_clean = str_squish(word_clean))
eq  <- read_csv(file.path(derived_dir, "bilingual_equivalence_by_word.csv"), show_col_types = FALSE)
# read as text, so that the AoA values of the submission are copied exactly as written
inv <- read_csv(file.path(derived_dir, "word_frequency_norm_inventory.csv"), col_types = cols(.default = "c"))
manual <- read_csv(file.path(data_dir, "manual_en_es.csv"), show_col_types = FALSE)

# ---- full norms, summarised by lemma (as 01_norms.R did before) ---------------
alonso <- read_excel(list.files(norm_dir, "Alonso.*\\.xlsx$", full.names = TRUE)[1]) |>
  transmute(es = normalize_text(word),
            aoa_alonso = averageAoA,
            freq_subtlex = `WrittenFreq_Subtlex-ESP_Log`) |>
  group_by(es) |> summarise(across(everything(), \(x) mean(x, na.rm = TRUE)), .groups = "drop") |>
  mutate(across(-es, \(x) ifelse(is.nan(x), NA, x)))

moreno_raw <- read_excel(list.files(norm_dir, "Moreno.*\\.xls$", full.names = TRUE)[1])
names(moreno_raw) <- tolower(gsub("[^A-Za-z0-9]+", "_", names(moreno_raw)))
moreno <- moreno_raw |>
  transmute(es = spanish, aoa_moreno = as.numeric(aoa),
            fam_moreno = as.numeric(fam), typ_moreno = as.numeric(tip)) |>
  separate_rows(es, sep = "\\s*/\\s*") |>
  mutate(es = normalize_text(es)) |>
  group_by(es) |> summarise(across(everything(), \(x) mean(x, na.rm = TRUE)), .groups = "drop") |>
  mutate(across(-es, \(x) ifelse(is.nan(x), NA, x)))

glasgow <- read_excel(list.files(norm_dir, "Scott.*\\.xls$", full.names = TRUE)[1],
                      sheet = 1, skip = 2, col_names = FALSE) |>
  select(word = 1, aoa = 21) |>
  mutate(en = normalize_text(word), aoa = suppressWarnings(as.numeric(aoa))) |>
  mutate(aoa = if_else(!is.na(aoa) & abs(aoa) > 100, aoa / 1000, aoa)) |>
  filter(!is.na(aoa)) |>
  group_by(en) |> summarise(aoa_glasgow = mean(aoa), .groups = "drop")

# ---- statistics of the full norms (z-scores in S2) ------------------------------
ref <- tribble(
  ~norm, ~variable, ~mean, ~sd, ~n,
  "Alonso et al. (2015)", "aoa_alonso", mean(alonso$aoa_alonso, na.rm = TRUE), sd(alonso$aoa_alonso, na.rm = TRUE), sum(!is.na(alonso$aoa_alonso)),
  "Scott et al. (2019)",  "aoa_glasgow", mean(glasgow$aoa_glasgow), sd(glasgow$aoa_glasgow), nrow(glasgow))

# ---- lemmas the concept map can look up --------------------------------------------
cand <- eq |> filter(language == "ingles", !is.na(translation_candidates)) |>
  select(category, word_clean, translation_candidates, translation_sources)
forms <- unique(c(
  resp |> filter(language == "espanol") |> pull(word_clean) |> normalize_text(),
  cand |> separate_rows(translation_candidates, sep = "\\s*\\|\\s*") |> pull(translation_candidates) |> normalize_text(),
  manual |> filter(!is.na(es_equiv), es_equiv != "") |> pull(es_equiv) |> normalize_text()))
lookup <- unique(c(forms, str_remove(forms, "es$"), str_remove(forms, "s$")))
en_forms <- resp |> filter(language == "ingles") |> pull(word_clean) |> normalize_text() |> unique()

write_csv(alonso |> filter(es %in% lookup) |> arrange(es), file.path(used_dir, "alonso_aoa_frequency.csv"))
write_csv(moreno |> filter(es %in% lookup) |> arrange(es), file.path(used_dir, "moreno_norms.csv"))
write_csv(glasgow |> filter(en %in% en_forms) |> arrange(en), file.path(used_dir, "glasgow_aoa.csv"))
write_csv(ref, file.path(used_dir, "norm_reference_stats.csv"))
write_csv(cand |> arrange(category, word_clean), file.path(used_dir, "translation_candidates.csv"))
write_csv(inv |>
            transmute(language, category, word_clean,
                      aoa_submitted = aoa, aoa_submitted_source = aoa_source,
                      in_category_norms = !is.na(moreno_aoa) | !is.na(izura_aoa) |
                        !is.na(moreno_typicality) | !is.na(izura_typicality)) |>
            arrange(language, category, word_clean),
          file.path(used_dir, "word_norm_inventory_submitted.csv"))
message("00c_extract_norms.R done: ", sum(alonso$es %in% lookup), " Alonso, ", sum(moreno$es %in% lookup),
        " Moreno and ", sum(glasgow$en %in% en_forms), " Glasgow entries kept")
