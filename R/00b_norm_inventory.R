# =============================================================================
# 00b_norm_inventory.R — word-level norm inventory and translation candidates
# -----------------------------------------------------------------------------
# Adapted from the script used for the original submission (build_word_norm_
# inventory.R): the responses are now read from the RIUBU deposit. It writes,
# to data/derived/, the translation candidates of each English response
# (bilingual_equivalence_by_word.csv, used by 01_norms.R) and the coalesced
# norm inventory of the original submission (word_frequency_norm_inventory.csv,
# used only for the "as submitted" AoA coding and the category-member check).
# Norm files are read from data/norms/ (see data/README.md).
# =============================================================================
library(readxl)
library(dplyr)
library(stringr)
library(purrr)
library(tidyr)
library(tibble)
library(janitor)
library(stringi)
library(readr)

norm_dir    <- Sys.getenv("SEM2L_NORMS", "data/norms")
derived_dir <- Sys.getenv("SEM2L_DERIVED", "data/derived")

normalize_text <- function(x) {
  x |>
    stringi::stri_trans_general("Latin-ASCII") |>
    str_to_lower() |>
    str_squish()
}

as_num <- function(x) {
  suppressWarnings(as.numeric(x))
}

collapse_values <- function(x) {
  out <- paste(sort(unique(na.omit(x[x != ""]))), collapse = " | ")
  na_if(out, "")
}

coalesce_with_source <- function(value_source_pairs) {
  values <- value_source_pairs[seq(1, length(value_source_pairs), by = 2)]
  sources <- value_source_pairs[seq(2, length(value_source_pairs), by = 2)]

  value <- values[[1]]
  source <- if_else(!is.na(value), sources[[1]], NA_character_)

  if (length(values) > 1) {
    for (i in 2:length(values)) {
      take <- is.na(value) & !is.na(values[[i]])
      value <- if_else(take, values[[i]], value)
      source <- if_else(take, sources[[i]], source)
    }
  }

  tibble(value = value, source = source)
}

z_score <- function(x) {
  mu <- mean(x, na.rm = TRUE)
  sigma <- sd(x, na.rm = TRUE)

  if (is.nan(mu) || is.na(sigma) || sigma == 0) {
    return(rep(NA_real_, length(x)))
  }

  (x - mu) / sigma
}

source_z_stats <- function(df, source_name) {
  stat_pair <- function(x) {
    x <- x[!is.na(x)]
    if (length(x) < 2 || sd(x) == 0) {
      return(c(mean = NA_real_, sd = NA_real_, n = length(x)))
    }
    c(mean = mean(x), sd = sd(x), n = length(x))
  }

  fam <- stat_pair(df$familiarity)
  freq <- stat_pair(df$lexical_frequency)
  typ <- stat_pair(df$typicality)

  tibble(
    norm_source = source_name,
    familiarity_mean = fam[["mean"]],
    familiarity_sd = fam[["sd"]],
    familiarity_n = fam[["n"]],
    lexical_frequency_mean = freq[["mean"]],
    lexical_frequency_sd = freq[["sd"]],
    lexical_frequency_n = freq[["n"]],
    typicality_mean = typ[["mean"]],
    typicality_sd = typ[["sd"]],
    typicality_n = typ[["n"]]
  )
}

add_source_z_scores <- function(df, stats) {
  df |>
    left_join(stats, by = "norm_source") |>
    mutate(
      familiarity_z = if_else(
        !is.na(familiarity) & !is.na(familiarity_sd) & familiarity_sd > 0,
        (familiarity - familiarity_mean) / familiarity_sd,
        NA_real_
      ),
      lexical_frequency_z = if_else(
        !is.na(lexical_frequency) & !is.na(lexical_frequency_sd) & lexical_frequency_sd > 0,
        (lexical_frequency - lexical_frequency_mean) / lexical_frequency_sd,
        NA_real_
      ),
      typicality_z = if_else(
        !is.na(typicality) & !is.na(typicality_sd) & typicality_sd > 0,
        (typicality - typicality_mean) / typicality_sd,
        NA_real_
      )
    ) |>
    select(
      -familiarity_mean, -familiarity_sd, -familiarity_n,
      -lexical_frequency_mean, -lexical_frequency_sd, -lexical_frequency_n,
      -typicality_mean, -typicality_sd, -typicality_n
    )
}

summarise_norm <- function(df, source_name) {
  df |>
    filter(!is.na(word_clean), word_clean != "") |>
    group_by(norm_source, language, category, word_clean) |>
    summarise(
      norm_word = first(na.omit(norm_word)),
      aoa = mean(aoa, na.rm = TRUE),
      familiarity = mean(familiarity, na.rm = TRUE),
      lexical_frequency = mean(lexical_frequency, na.rm = TRUE),
      typicality = mean(typicality, na.rm = TRUE),
      n_norm_rows = n(),
      norm_records = paste(unique(na.omit(norm_record)), collapse = " | "),
      .groups = "drop"
    ) |>
    mutate(
      across(c(aoa, familiarity, lexical_frequency, typicality), ~ if_else(is.nan(.x), NA_real_, .x)),
      source_label = source_name
    )
}

# Responses come from the RIUBU deposit (00a_import_riubu.R), not from the
# original transcription files.
responses_long <- read_csv(file.path(derived_dir, "responses_long_one_word_per_row.csv"),
                           show_col_types = FALSE)

word_inventory <- responses_long |>
  group_by(language, category, word_clean) |>
  summarise(
    n_occurrences = n(),
    n_participants = n_distinct(participant_uid),
    original_forms = paste(sort(unique(word_original)), collapse = " | "),
    first_seen_original = first(word_original),
    .groups = "drop"
  ) |>
  arrange(language, category, desc(n_occurrences), word_clean)

moreno_file <- list.files(norm_dir, pattern = "Moreno.*\\.xls$", full.names = TRUE)[1]
alonso_file <- list.files(norm_dir, pattern = "Alonso.*\\.xlsx$", full.names = TRUE)[1]
izura_file <- file.path(norm_dir, "Izura norms.xlsx")
scott_file <- list.files(norm_dir, pattern = "Scott.*\\.xls$", full.names = TRUE)[1]
mrc_file <- file.path(norm_dir, "mrc_1054", "mrc2.dct")

category_map <- c(
  "Animals" = "animales",
  "Insects" = "animales",
  "Fruits" = "frutas",
  "Body Parts" = "cuerpo",
  "Clothing" = "ropa"
)

norms_base_moreno <- read_excel(moreno_file, sheet = 1) |>
  clean_names() |>
  mutate(
    spanish = str_trim(spanish),
    translation_british_english = str_trim(translation_british_english),
    category = unname(category_map[semantic_category])
  )

moreno_stats_corpus <- norms_base_moreno |>
  transmute(
    familiarity = as_num(fam),
    lexical_frequency = as_num(lf_log),
    typicality = as_num(tip)
  )

moreno_es <- norms_base_moreno |>
  filter(!is.na(category)) |>
  mutate(norm_word = spanish) |>
  separate_rows(norm_word, sep = "\\s*/\\s*") |>
  transmute(
    norm_source = "Moreno",
    language = "espanol",
    category,
    word_clean = normalize_text(norm_word),
    norm_word,
    aoa = as_num(ao_a),
    familiarity = as_num(fam),
    lexical_frequency = as_num(lf_log),
    typicality = as_num(tip),
    norm_record = paste(spanish, translation_british_english, semantic_category, sep = " / ")
  ) |>
  summarise_norm("Moreno")

moreno_en <- norms_base_moreno |>
  filter(!is.na(category)) |>
  mutate(norm_word = translation_british_english) |>
  separate_rows(norm_word, sep = "\\s*/\\s*") |>
  transmute(
    norm_source = "Moreno",
    language = "ingles",
    category,
    word_clean = normalize_text(norm_word),
    norm_word,
    aoa = as_num(ao_a),
    familiarity = as_num(fam),
    lexical_frequency = as_num(lf_log),
    typicality = as_num(tip),
    norm_record = paste(spanish, translation_british_english, semantic_category, sep = " / ")
  )

moreno_en_extra <- moreno_en |>
  filter(word_clean %in% c("foot", "feet", "glove", "gloves")) |>
  mutate(
    word_clean = recode(
      word_clean,
      "foot" = "feet",
      "feet" = "foot",
      "glove" = "gloves",
      "gloves" = "glove"
    ),
    norm_word = word_clean,
    norm_record = paste0(norm_record, " / controlled variant from extractInfo.R")
  )

moreno_en <- bind_rows(moreno_en, moreno_en_extra) |>
  summarise_norm("Moreno")

read_izura_sheet <- function(sheet) {
  sheet_category <- recode(
    sheet,
    "Animals" = "animales",
    "Body Parts" = "cuerpo",
    "Clothing" = "ropa",
    .default = NA_character_
  )

  read_excel(izura_file, sheet = sheet, col_names = FALSE, skip = 5) |>
    select(1:8) |>
    set_names(c(
      "term", "typicality", "familiarity", "aoa", "imageability",
      "lexical_availability", "word_frequency", "word_length"
    )) |>
    mutate(across(everything(), as.character)) |>
    filter(!is.na(term)) |>
    mutate(
      term = str_squish(as.character(term)),
      spanish_word = str_squish(str_remove(term, "\\s*\\([^)]*\\)")),
      english_word = str_match(term, "\\(([^)]*)\\)")[, 2],
      category = sheet_category
    )
}

izura_raw <- map_dfr(excel_sheets(izura_file), read_izura_sheet)

izura_stats_corpus <- izura_raw |>
  transmute(
    familiarity = as_num(familiarity),
    lexical_frequency = as_num(word_frequency),
    typicality = as_num(typicality)
  )

izura_es <- izura_raw |>
  filter(!is.na(category)) |>
  transmute(
    norm_source = "Izura",
    language = "espanol",
    category,
    word_clean = normalize_text(spanish_word),
    norm_word = spanish_word,
    aoa = as_num(aoa),
    familiarity = as_num(familiarity),
    lexical_frequency = as_num(word_frequency),
    typicality = as_num(typicality),
    norm_record = term
  ) |>
  summarise_norm("Izura")

izura_en <- izura_raw |>
  filter(!is.na(category), !is.na(english_word)) |>
  transmute(
    norm_source = "Izura",
    language = "ingles",
    category,
    word_clean = normalize_text(english_word),
    norm_word = english_word,
    aoa = as_num(aoa),
    familiarity = as_num(familiarity),
    lexical_frequency = as_num(word_frequency),
    typicality = as_num(typicality),
    norm_record = term
  ) |>
  summarise_norm("Izura")

alonso_raw <- read_excel(alonso_file, sheet = 1) |>
  clean_names() |>
  transmute(
    norm_source = "Alonso",
    language = "espanol",
    category = NA_character_,
    word_clean = normalize_text(word),
    norm_word = str_trim(word),
    aoa = as_num(average_ao_a),
    familiarity = NA_real_,
    lexical_frequency = as_num(oral_freq_log),
    typicality = NA_real_,
    norm_record = word
  )

alonso_stats_corpus <- alonso_raw |>
  transmute(
    familiarity,
    lexical_frequency,
    typicality
  )

alonso <- alonso_raw |>
  summarise_norm("Alonso")

scale_scott <- function(x) {
  x <- as_num(x)
  if_else(!is.na(x) & abs(x) > 100, x / 1000, x)
}

scott_raw <- read_excel(
  scott_file,
  sheet = 1,
  skip = 2,
  col_names = c(
    "word", "length", "arou_m", "arou_sd", "arou_n", "val_m", "val_sd", "val_n",
    "dom_m", "dom_sd", "dom_n", "cnc_m", "cnc_sd", "cnc_n", "imag_m", "imag_sd",
    "imag_n", "fam_m", "fam_sd", "fam_n", "aoa_m", "aoa_sd", "aoa_n", "size_m",
    "size_sd", "size_n", "gend_m", "gend_sd", "gend_n"
  )
) |>
  transmute(
    norm_source = "Scott",
    language = "ingles",
    category = NA_character_,
    word_clean = normalize_text(word),
    norm_word = str_trim(word),
    aoa = scale_scott(aoa_m),
    familiarity = scale_scott(fam_m),
    lexical_frequency = NA_real_,
    typicality = NA_real_,
    norm_record = word
  )

scott_stats_corpus <- scott_raw |>
  transmute(
    familiarity,
    lexical_frequency,
    typicality
  )

scott <- scott_raw |>
  summarise_norm("Scott")

read_mrc_raw <- function(path) {
  if (!file.exists(path)) {
    return(tibble(
      norm_source = character(),
      language = character(),
      category = character(),
      word_clean = character(),
      norm_word = character(),
      aoa = numeric(),
      familiarity = numeric(),
      lexical_frequency = numeric(),
      typicality = numeric(),
      norm_record = character()
    ))
  }

  lines <- readLines(path, warn = FALSE)
  before_pipe <- str_split_fixed(lines, "\\|", 2)[, 1]
  word <- str_trim(str_sub(before_pipe, 52))

  tibble(
    norm_source = "MRC",
    language = "ingles",
    category = NA_character_,
    word_clean = normalize_text(word),
    norm_word = str_to_lower(word),
    aoa = na_if(as_num(str_sub(lines, 41, 43)), 0) / 100,
    familiarity = na_if(as_num(str_sub(lines, 26, 28)), 0) / 100,
    lexical_frequency = na_if(as_num(str_sub(lines, 6, 10)), 0),
    typicality = NA_real_,
    norm_record = word
  ) |>
    filter(!is.na(word_clean), word_clean != "")
}

mrc_raw <- read_mrc_raw(mrc_file)

mrc_stats_corpus <- mrc_raw |>
  transmute(
    familiarity,
    lexical_frequency,
    typicality
  )

mrc <- mrc_raw |>
  summarise_norm("MRC")

moreno_translation_pairs <- norms_base_moreno |>
  filter(!is.na(category)) |>
  transmute(
    category,
    spanish_variant = spanish,
    english_variant = translation_british_english,
    translation_source = "Moreno"
  ) |>
  separate_rows(spanish_variant, sep = "\\s*/\\s*") |>
  separate_rows(english_variant, sep = "\\s*/\\s*") |>
  mutate(
    spanish_clean = normalize_text(spanish_variant),
    english_clean = normalize_text(english_variant)
  )

izura_translation_pairs <- izura_raw |>
  filter(!is.na(category), !is.na(english_word)) |>
  transmute(
    category,
    spanish_variant = spanish_word,
    english_variant = english_word,
    translation_source = "Izura"
  ) |>
  mutate(
    spanish_clean = normalize_text(spanish_variant),
    english_clean = normalize_text(english_variant)
  )

translation_pairs <- bind_rows(moreno_translation_pairs, izura_translation_pairs) |>
  filter(
    !is.na(spanish_clean), spanish_clean != "",
    !is.na(english_clean), english_clean != ""
  ) |>
  distinct(category, spanish_clean, english_clean, translation_source) |>
  group_by(category, spanish_clean, english_clean) |>
  summarise(
    translation_sources = collapse_values(translation_source),
    .groups = "drop"
  )

source_z_parameters <- bind_rows(
  source_z_stats(moreno_stats_corpus, "Moreno"),
  source_z_stats(izura_stats_corpus, "Izura"),
  source_z_stats(alonso_stats_corpus, "Alonso"),
  source_z_stats(scott_stats_corpus, "Scott"),
  source_z_stats(mrc_stats_corpus, "MRC")
)

norm_candidates <- bind_rows(moreno_es, moreno_en, izura_es, izura_en, alonso, scott, mrc) |>
  add_source_z_scores(source_z_parameters)

norm_wide <- word_inventory |>
  left_join(
    norm_candidates |> filter(norm_source == "Moreno") |>
      select(
        language, category, word_clean,
        moreno_aoa = aoa,
        moreno_familiarity = familiarity,
        moreno_familiarity_z = familiarity_z,
        moreno_lexical_frequency = lexical_frequency,
        moreno_lexical_frequency_z = lexical_frequency_z,
        moreno_typicality = typicality,
        moreno_typicality_z = typicality_z,
        moreno_rows = n_norm_rows,
        moreno_records = norm_records
      ),
    by = c("language", "category", "word_clean"),
    suffix = c("", "_moreno")
  ) |>
  left_join(
    norm_candidates |> filter(norm_source == "Izura") |>
      select(
        language, category, word_clean,
        izura_aoa = aoa,
        izura_familiarity = familiarity,
        izura_familiarity_z = familiarity_z,
        izura_lexical_frequency = lexical_frequency,
        izura_lexical_frequency_z = lexical_frequency_z,
        izura_typicality = typicality,
        izura_typicality_z = typicality_z,
        izura_rows = n_norm_rows,
        izura_records = norm_records
      ),
    by = c("language", "category", "word_clean")
  ) |>
  left_join(
    norm_candidates |> filter(norm_source == "Alonso") |>
      select(
        language, word_clean,
        alonso_aoa = aoa,
        alonso_lexical_frequency = lexical_frequency,
        alonso_lexical_frequency_z = lexical_frequency_z,
        alonso_rows = n_norm_rows,
        alonso_records = norm_records
      ),
    by = c("language", "word_clean")
  ) |>
  left_join(
    norm_candidates |> filter(norm_source == "Scott") |>
      select(
        language, word_clean,
        scott_aoa = aoa,
        scott_familiarity = familiarity,
        scott_familiarity_z = familiarity_z,
        scott_rows = n_norm_rows,
        scott_records = norm_records
      ),
    by = c("language", "word_clean")
  ) |>
  left_join(
    norm_candidates |> filter(norm_source == "MRC") |>
      select(
        language, word_clean,
        mrc_aoa = aoa,
        mrc_familiarity = familiarity,
        mrc_familiarity_z = familiarity_z,
        mrc_lexical_frequency = lexical_frequency,
        mrc_lexical_frequency_z = lexical_frequency_z,
        mrc_rows = n_norm_rows,
        mrc_records = norm_records
      ),
    by = c("language", "word_clean")
  )

aoa_final <- coalesce_with_source(list(
  norm_wide$moreno_aoa, "Moreno",
  norm_wide$izura_aoa, "Izura",
  norm_wide$alonso_aoa, "Alonso",
  norm_wide$scott_aoa, "Scott",
  norm_wide$mrc_aoa, "MRC"
))

familiarity_final <- coalesce_with_source(list(
  norm_wide$moreno_familiarity, "Moreno",
  norm_wide$izura_familiarity, "Izura",
  norm_wide$scott_familiarity, "Scott",
  norm_wide$mrc_familiarity, "MRC"
))

frequency_final <- coalesce_with_source(list(
  norm_wide$moreno_lexical_frequency, "Moreno",
  norm_wide$izura_lexical_frequency, "Izura",
  norm_wide$alonso_lexical_frequency, "Alonso",
  norm_wide$mrc_lexical_frequency, "MRC"
))

typicality_final <- coalesce_with_source(list(
  norm_wide$moreno_typicality, "Moreno",
  norm_wide$izura_typicality, "Izura"
))

word_norm_inventory <- norm_wide |>
  mutate(
    aoa = aoa_final$value,
    aoa_source = aoa_final$source,
    familiarity = familiarity_final$value,
    familiarity_source = familiarity_final$source,
    familiarity_z = case_when(
      familiarity_source == "Moreno" ~ moreno_familiarity_z,
      familiarity_source == "Izura" ~ izura_familiarity_z,
      familiarity_source == "Scott" ~ scott_familiarity_z,
      familiarity_source == "MRC" ~ mrc_familiarity_z,
      TRUE ~ NA_real_
    ),
    lexical_frequency = frequency_final$value,
    lexical_frequency_source = frequency_final$source,
    lexical_frequency_z = case_when(
      lexical_frequency_source == "Moreno" ~ moreno_lexical_frequency_z,
      lexical_frequency_source == "Izura" ~ izura_lexical_frequency_z,
      lexical_frequency_source == "Alonso" ~ alonso_lexical_frequency_z,
      lexical_frequency_source == "MRC" ~ mrc_lexical_frequency_z,
      TRUE ~ NA_real_
    ),
    lexical_frequency_unified = lexical_frequency_z,
    typicality = typicality_final$value,
    typicality_source = typicality_final$source,
    typicality_z = case_when(
      typicality_source == "Moreno" ~ moreno_typicality_z,
      typicality_source == "Izura" ~ izura_typicality_z,
      TRUE ~ NA_real_
    ),
    matched_any_norm = if_else(
      !is.na(aoa) | !is.na(familiarity) | !is.na(lexical_frequency) | !is.na(typicality),
      TRUE,
      FALSE
    ),
    norm_sources_used = pmap_chr(
      list(aoa_source, familiarity_source, lexical_frequency_source, typicality_source),
      \(a, f, lf, t) paste(sort(unique(na.omit(c(a, f, lf, t)))), collapse = " | ")
    ),
    norm_sources_used = na_if(norm_sources_used, "")
  ) |>
  select(
    language, category, word_clean, first_seen_original, original_forms,
    n_occurrences, n_participants,
    aoa, aoa_source,
    familiarity, familiarity_z, familiarity_source,
    lexical_frequency, lexical_frequency_z, lexical_frequency_unified, lexical_frequency_source,
    typicality, typicality_z, typicality_source,
    matched_any_norm, norm_sources_used,
    moreno_aoa, moreno_familiarity, moreno_familiarity_z,
    moreno_lexical_frequency, moreno_lexical_frequency_z,
    moreno_typicality, moreno_typicality_z, moreno_rows,
    izura_aoa, izura_familiarity, izura_familiarity_z,
    izura_lexical_frequency, izura_lexical_frequency_z,
    izura_typicality, izura_typicality_z, izura_rows,
    alonso_aoa, alonso_lexical_frequency, alonso_lexical_frequency_z, alonso_rows,
    scott_aoa, scott_familiarity, scott_familiarity_z, scott_rows,
    mrc_aoa, mrc_familiarity, mrc_familiarity_z,
    mrc_lexical_frequency, mrc_lexical_frequency_z, mrc_rows,
    moreno_records, izura_records, alonso_records, scott_records, mrc_records
  ) |>
  arrange(language, category, desc(n_occurrences), word_clean)

spanish_test_words <- word_inventory |>
  filter(language == "espanol") |>
  transmute(
    category,
    spanish_clean = word_clean,
    spanish_original_forms = original_forms,
    spanish_n_occurrences = n_occurrences,
    spanish_n_participants = n_participants
  )

english_test_words <- word_inventory |>
  filter(language == "ingles") |>
  transmute(
    category,
    english_clean = word_clean,
    english_original_forms = original_forms,
    english_n_occurrences = n_occurrences,
    english_n_participants = n_participants
  )

bilingual_translation_pairs_in_tests <- translation_pairs |>
  left_join(spanish_test_words, by = c("category", "spanish_clean")) |>
  left_join(english_test_words, by = c("category", "english_clean")) |>
  mutate(
    spanish_in_tests = !is.na(spanish_n_occurrences),
    english_in_tests = !is.na(english_n_occurrences),
    pair_present_in_both_languages = spanish_in_tests & english_in_tests
  ) |>
  filter(spanish_in_tests | english_in_tests) |>
  arrange(category, desc(pair_present_in_both_languages), spanish_clean, english_clean)

spanish_equivalence_by_word <- spanish_test_words |>
  left_join(
    bilingual_translation_pairs_in_tests |>
      filter(spanish_in_tests) |>
      group_by(category, spanish_clean) |>
      summarise(
        translation_candidates = collapse_values(english_clean),
        translation_sources = collapse_values(translation_sources),
        equivalents_found_in_other_language = collapse_values(english_clean[english_in_tests]),
        equivalent_original_forms = collapse_values(english_original_forms[english_in_tests]),
        equivalent_n_occurrences = sum(english_n_occurrences[english_in_tests], na.rm = TRUE),
        .groups = "drop"
      ),
    by = c("category", "spanish_clean")
  ) |>
  transmute(
    language = "espanol",
    other_language = "ingles",
    category,
    word_clean = spanish_clean,
    original_forms = spanish_original_forms,
    n_occurrences = spanish_n_occurrences,
    n_participants = spanish_n_participants,
    translation_candidates,
    translation_sources,
    equivalents_found_in_other_language,
    equivalent_original_forms,
    equivalent_n_occurrences = if_else(is.na(equivalent_n_occurrences), NA_real_, equivalent_n_occurrences),
    has_translation_in_norms = !is.na(translation_candidates),
    has_equivalent_in_other_language_tests = !is.na(equivalents_found_in_other_language)
  )

english_equivalence_by_word <- english_test_words |>
  left_join(
    bilingual_translation_pairs_in_tests |>
      filter(english_in_tests) |>
      group_by(category, english_clean) |>
      summarise(
        translation_candidates = collapse_values(spanish_clean),
        translation_sources = collapse_values(translation_sources),
        equivalents_found_in_other_language = collapse_values(spanish_clean[spanish_in_tests]),
        equivalent_original_forms = collapse_values(spanish_original_forms[spanish_in_tests]),
        equivalent_n_occurrences = sum(spanish_n_occurrences[spanish_in_tests], na.rm = TRUE),
        .groups = "drop"
      ),
    by = c("category", "english_clean")
  ) |>
  transmute(
    language = "ingles",
    other_language = "espanol",
    category,
    word_clean = english_clean,
    original_forms = english_original_forms,
    n_occurrences = english_n_occurrences,
    n_participants = english_n_participants,
    translation_candidates,
    translation_sources,
    equivalents_found_in_other_language,
    equivalent_original_forms,
    equivalent_n_occurrences = if_else(is.na(equivalent_n_occurrences), NA_real_, equivalent_n_occurrences),
    has_translation_in_norms = !is.na(translation_candidates),
    has_equivalent_in_other_language_tests = !is.na(equivalents_found_in_other_language)
  )

bilingual_equivalence_by_word <- bind_rows(spanish_equivalence_by_word, english_equivalence_by_word) |>
  arrange(language, category, desc(n_occurrences), word_clean)

coverage_summary <- word_norm_inventory |>
  group_by(language, category) |>
  summarise(
    n_words = n(),
    n_occurrences = sum(n_occurrences),
    words_with_any_norm = sum(matched_any_norm),
    pct_words_with_any_norm = words_with_any_norm / n_words,
    words_with_aoa = sum(!is.na(aoa)),
    pct_words_with_aoa = words_with_aoa / n_words,
    words_with_familiarity = sum(!is.na(familiarity)),
    words_with_frequency = sum(!is.na(lexical_frequency)),
    words_with_typicality = sum(!is.na(typicality)),
    .groups = "drop"
  )

unmatched_words <- word_norm_inventory |>
  filter(!matched_any_norm) |>
  select(language, category, word_clean, first_seen_original, original_forms, n_occurrences, n_participants)

write_csv(word_inventory, file.path(derived_dir, "word_frequency_inventory.csv"))
write_csv(norm_candidates, file.path(derived_dir, "norm_candidates_clean.csv"))
write_csv(source_z_parameters, file.path(derived_dir, "norm_source_z_parameters.csv"))
write_csv(word_norm_inventory, file.path(derived_dir, "word_frequency_norm_inventory.csv"))
write_csv(translation_pairs, file.path(derived_dir, "bilingual_translation_pairs.csv"))
write_csv(bilingual_translation_pairs_in_tests, file.path(derived_dir, "bilingual_translation_pairs_in_tests.csv"))
write_csv(bilingual_equivalence_by_word, file.path(derived_dir, "bilingual_equivalence_by_word.csv"))
write_csv(coverage_summary, file.path(derived_dir, "word_norm_coverage_summary.csv"))
write_csv(unmatched_words, file.path(derived_dir, "word_norm_unmatched_words.csv"))

cat("Generated word norm inventory\n")
cat("Responses:", nrow(responses_long), "\n")
cat("Unique word/category/language rows:", nrow(word_norm_inventory), "\n")
cat("Rows with any norm:", sum(word_norm_inventory$matched_any_norm), "\n")
cat("Output:", file.path(derived_dir, "word_frequency_norm_inventory.csv"), "\n")
