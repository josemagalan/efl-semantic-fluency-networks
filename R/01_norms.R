# =============================================================================
# 01_norms.R  —  Harmonized lexical norms
# -----------------------------------------------------------------------------
# Why: the submitted analysis coalesced AoA from five sources on different
# scales (Moreno and Glasgow: 1–7 ratings; Alonso and Izura: years) and kept it
# "on its original scale". English words mostly received Spanish norms through
# translation. Provenance, coverage and comparability are made explicit here.
#
# What this script does:
#   * Builds a concept map: every response word -> one Spanish concept lemma.
#     Spanish words map to themselves (with a plural fallback); English words
#     map through the translation pairs of the norm files (Moreno, Izura) and,
#     where absent, through a hand-coded dictionary (manual_en_es.csv), to be
#     checked by the team. When an English word has several Spanish candidates,
#     the concept is the candidate most Spanish children produced in the same
#     category (list in outputs/norms_english_concept_choice.csv).
#   * PRIMARY coding (concept-level, single source, same scale both languages):
#       AoA        = Alonso et al. (2015), years
#       frequency  = SUBTLEX-ESP written log frequency (column in Alonso file)
#       familiarity, typicality = Moreno-Martínez et al. (2014), 1–5 ratings
#   * SENSITIVITY codings:
#       S1 AoA Moreno (concept-level, same norm both languages, 1–7 ratings)
#       S2 language-native AoA: Spanish words Alonso, English words Glasgow
#          (Scott et al., 2019), each z-scored within its full norm
#   * Writes token-level norms, a source/scale table and a coverage table.
#
# Inputs : data/responses_long_one_word_per_row.csv, data/bilingual_translation_pairs.csv,
#          data/bilingual_equivalence_by_word.csv, norm files in data/
# Outputs: outputs/norms_token_level.csv, norms_sources.csv,
#          norms_coverage.csv, norms_english_concept_choice.csv
# =============================================================================

suppressMessages({library(tidyverse); library(readxl)})

data_dir <- Sys.getenv("SEM2L_DATA", "data")
out_dir  <- Sys.getenv("SEM2L_OUT",  "outputs")
norm_dir <- Sys.getenv("SEM2L_NORMS", "data/norms")
derived_dir <- Sys.getenv("SEM2L_DERIVED", "data/derived")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

normalize_text <- function(x) {            # same as build_word_norm_inventory.R
  x |> stringi::stri_trans_general("Latin-ASCII") |> str_to_lower() |> str_squish()
}

# ---- responses ---------------------------------------------------------------
resp <- read_csv(file.path(derived_dir, "responses_long_one_word_per_row.csv"),
                 show_col_types = FALSE) |>
  mutate(word_clean = str_squish(word_clean))

# ---- norm files ----------------------------------------------------------------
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
  select(word = 1, aoa = 21) |>                       # AoA mean column, as in build_word_norm_inventory.R
  mutate(en = normalize_text(word), aoa = suppressWarnings(as.numeric(aoa))) |>
  mutate(aoa = if_else(!is.na(aoa) & abs(aoa) > 100, aoa / 1000, aoa)) |>
  filter(!is.na(aoa)) |>
  group_by(en) |> summarise(aoa_glasgow = mean(aoa), .groups = "drop")

# z-scores within the FULL norm (reference = whole published norm)
alonso_aoa_mu <- mean(alonso$aoa_alonso, na.rm = TRUE); alonso_aoa_sd <- sd(alonso$aoa_alonso, na.rm = TRUE)
glasgow_mu    <- mean(glasgow$aoa_glasgow);             glasgow_sd    <- sd(glasgow$aoa_glasgow)

# ---- concept map ----------------------------------------------------------------
# Plural -> singular. (1) If the Spanish children themselves wrote the singular,
# the plural is merged into it (guantes -> guante, calzoncillos -> calzoncillo).
# (2) Otherwise a form listed in the norms stays as it is (gafas, medias), and
# (3) other plurals are reduced when the singular is a norm lemma.
in_norms <- unique(c(alonso$es, moreno$es))
es_forms <- resp |> filter(language == "espanol") |> pull(word_clean) |> normalize_text() |> unique()
sing_es <- function(x) {
  s1 <- str_remove(x, "es$"); s2 <- str_remove(x, "s$")
  case_when(s1 != x & s1 %in% es_forms ~ s1,
            s2 != x & s2 %in% es_forms ~ s2,
            x %in% in_norms ~ x,
            s1 != x & s1 %in% in_norms ~ s1,
            s2 != x & s2 %in% in_norms ~ s2,
            TRUE ~ x)
}

eq <- read_csv(file.path(derived_dir, "bilingual_equivalence_by_word.csv"), show_col_types = FALSE)
en_pairs <- eq |>
  filter(language == "ingles", !is.na(translation_candidates)) |>
  select(category, word_clean, es = translation_candidates) |>
  separate_rows(es, sep = "\\s*\\|\\s*") |>
  mutate(es_orig = normalize_text(es), es = sing_es(es_orig), map_source = "norm translation pairs")

manual <- read_csv(file.path(data_dir, "manual_en_es.csv"),
                   show_col_types = FALSE) |>
  filter(!is.na(es_equiv), es_equiv != "") |>
  transmute(category, word_clean, es_orig = normalize_text(es_equiv), es = sing_es(es_orig), map_source = "manual (review)")

en_map <- bind_rows(en_pairs, anti_join(manual, en_pairs, by = c("category", "word_clean"))) |>
  distinct(category, word_clean, es, .keep_all = TRUE)

# ---- one Spanish concept per English word --------------------------------------------
# An English word can have several Spanish translation candidates (ear: oido | oreja).
# The concept is the candidate that most Spanish children of the same category
# produced (ties: alphabetical). The same concept is used for norms, networks,
# overlap and communities. All candidates are kept in `concept_candidates`.
es_words <- resp |> filter(language == "espanol") |> distinct(category, word_clean) |>
  mutate(es_orig = normalize_text(word_clean), es = sing_es(es_orig), map_source = "self")
es_producers <- resp |> filter(language == "espanol") |>
  mutate(es = sing_es(normalize_text(word_clean))) |>
  group_by(category, es) |> summarise(n_es_children = n_distinct(participant_uid), .groups = "drop")
en_choice <- en_map |>
  left_join(es_producers, by = c("category", "es")) |>
  mutate(n_es_children = replace_na(n_es_children, 0L)) |>
  group_by(category, word_clean) |>
  mutate(concept_candidates = paste(sort(unique(es)), collapse = " | "),
         n_candidates = n_distinct(es)) |>
  arrange(desc(n_es_children), es, .by_group = TRUE) |>
  slice(1) |> ungroup()
write_csv(en_choice |> filter(n_candidates > 1) |>
            select(category, word_clean, concept_es = es, n_es_children, concept_candidates, map_source),
          file.path(out_dir, "norms_english_concept_choice.csv"))

# ---- token-level norms ------------------------------------------------------------
NORM_VARS <- c("aoa_alonso", "freq_subtlex", "aoa_moreno", "fam_moreno", "typ_moreno")
# Norms of the concept lemma; if the lemma has none, those of the form as written
# (espinacas, shorts are in the norms only in the plural).
add_norms <- function(df) {
  out <- df |> left_join(alonso, by = "es") |> left_join(moreno, by = "es")
  alt <- df |> select(es_orig) |> left_join(alonso, by = c("es_orig" = "es")) |>
    left_join(moreno, by = c("es_orig" = "es"))
  for (v in NORM_VARS) out[[v]] <- coalesce(out[[v]], alt[[v]])
  out
}

es_norms <- es_words |> add_norms() |>
  transmute(category, word_clean, map_source, concept_es = es, concept_candidates = es,
            across(all_of(NORM_VARS)), language = "espanol")

# English: norms of the chosen concept; where that concept has no norm value,
# the mean over the other translation candidates is used (fallback).
en_cand_mean <- en_map |> add_norms() |>
  group_by(category, word_clean) |>
  summarise(across(all_of(NORM_VARS), \(x) if (all(is.na(x))) NA_real_ else mean(x, na.rm = TRUE)),
            .groups = "drop")
en_norms <- en_choice |> add_norms() |>
  transmute(category, word_clean, map_source, concept_es = es, concept_candidates,
            across(all_of(NORM_VARS))) |>
  left_join(en_cand_mean, by = c("category", "word_clean"), suffix = c("", "_candmean"))
for (v in NORM_VARS) en_norms[[v]] <- coalesce(en_norms[[v]], en_norms[[paste0(v, "_candmean")]])
en_norms <- en_norms |> select(-ends_with("_candmean")) |> mutate(language = "ingles")

word_norms <- bind_rows(es_norms, en_norms)

tokens <- resp |>
  left_join(word_norms, by = c("language", "category", "word_clean")) |>
  mutate(en_norm = if_else(language == "ingles", normalize_text(word_clean), NA_character_)) |>
  left_join(glasgow, by = c("en_norm" = "en")) |>
  mutate(
    aoa_native_z = case_when(
      language == "espanol" ~ (aoa_alonso - alonso_aoa_mu) / alonso_aoa_sd,
      language == "ingles"  ~ (aoa_glasgow - glasgow_mu) / glasgow_sd),
    map_source = replace_na(map_source, "unmapped")
  ) |>
  select(-en_norm)

write_csv(tokens, file.path(out_dir, "norms_token_level.csv"))

# ---- documentation tables ------------------------------------------------------------
sources <- tribble(
  ~property, ~coding, ~source, ~reference_population, ~scale, ~assignment_spanish, ~assignment_english,
  "AoA", "primary", "Alonso et al. (2015)", "Spanish adults (subjective AoA estimates)", "years", "direct", "via Spanish translation equivalent",
  "Frequency", "primary", "SUBTLEX-ESP (Cuetos et al., 2011), via Alonso et al. (2015) file", "Spanish film subtitles", "log10 frequency", "direct", "via Spanish translation equivalent",
  "Familiarity", "primary", "Moreno-Martínez et al. (2014)", "Spanish adults", "1–5 rating", "direct", "via Spanish translation equivalent",
  "Typicality", "primary", "Moreno-Martínez et al. (2014)", "Spanish adults", "1–5 rating", "direct", "via Spanish translation equivalent",
  "AoA", "S1", "Moreno-Martínez et al. (2014)", "Spanish adults", "1–7 rating", "direct", "via Spanish translation equivalent",
  "AoA", "S2", "Alonso et al. (2015) / Scott et al. (2019, Glasgow Norms)", "Spanish adults / British adults", "z within full norm", "direct (Alonso)", "direct (Glasgow)"
)
write_csv(sources, file.path(out_dir, "norms_sources.csv"))

coverage <- tokens |>
  group_by(language, category) |>
  summarise(n_tokens = n(),
            mapped_to_concept = mean(map_source != "unmapped"),
            aoa_alonso = mean(!is.na(aoa_alonso)),
            freq_subtlex = mean(!is.na(freq_subtlex)),
            fam_moreno = mean(!is.na(fam_moreno)),
            typ_moreno = mean(!is.na(typ_moreno)),
            aoa_moreno_S1 = mean(!is.na(aoa_moreno)),
            aoa_native_S2 = mean(!is.na(aoa_native_z)),
            .groups = "drop")
coverage <- bind_rows(coverage,
  tokens |> group_by(language) |>
    summarise(category = "all", n_tokens = n(),
              mapped_to_concept = mean(map_source != "unmapped"),
              aoa_alonso = mean(!is.na(aoa_alonso)), freq_subtlex = mean(!is.na(freq_subtlex)),
              fam_moreno = mean(!is.na(fam_moreno)), typ_moreno = mean(!is.na(typ_moreno)),
              aoa_moreno_S1 = mean(!is.na(aoa_moreno)), aoa_native_S2 = mean(!is.na(aoa_native_z)),
              .groups = "drop")) |>
  mutate(across(where(is.double) & !n_tokens, \(x) round(x, 3)))
write_csv(coverage, file.path(out_dir, "norms_coverage.csv"))

message("01_norms.R done: ", nrow(tokens), " tokens")
