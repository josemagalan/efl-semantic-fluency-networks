# =============================================================================
# 02_clean_corpus.R  —  Repetitions and possible intrusions
# -----------------------------------------------------------------------------
# Question addressed: were repetitions and errors nodes of the networks?
# In the submitted pipeline, responses_long_one_word_per_row.csv (9,070 tokens)
# kept within-task repetitions; edges dropped only self-loops (from != to), and
# productivity used n_tokens (repetitions included).
#
# This script:
#   * flags within-task repetitions (2nd+ occurrence of a word in the same
#     child x language x category sequence) -> removed in the cleaned corpus;
#   * flags word types that may not be category members, for manual review:
#       - "vegetable_in_fruits": vegetables in the fruit task (pending the
#         wording of the response sheet: "frutas" vs "frutas y verduras")
#       - "manual_flag": items flagged in manual_en_es.csv as non-members
#       - "not_in_category_norms": type absent from the category lists of
#         Moreno-Martínez (2014) and Izura et al. (2005) (most are valid
#         low-frequency members; listed only to support the review)
#   * by default KEEPS possible intrusions (decision pending), and writes
#     responses_clean.csv, with serial positions renumbered after removing
#     repetitions.
#
# Inputs : data/derived/responses_long_one_word_per_row.csv, data/norms_used/word_norm_inventory_submitted.csv,
#          data/manual_en_es.csv, outputs/norms_token_level.csv (01_norms.R)
# Outputs: outputs/responses_clean.csv,
#          outputs/review_repetitions_intrusions.csv  (for the team)
#          outputs/cleaning_summary.csv
#          outputs/norms_coverage.csv     (Table S2, on the analysed responses)
# Switch : SEM2L_DROP_INTRUSIONS = "manual" (default: drop the English responses that
#          manual_en_es.csv marks as non-members or non-words), "none", "vegetables", "all"
# =============================================================================

suppressMessages(library(tidyverse))
data_dir <- Sys.getenv("SEM2L_DATA", "data")
out_dir  <- Sys.getenv("SEM2L_OUT",  "outputs")
derived_dir <- Sys.getenv("SEM2L_DERIVED", "data/derived")
used_dir <- Sys.getenv("SEM2L_NORMS_USED", "data/norms_used")
drop_opt <- Sys.getenv("SEM2L_DROP_INTRUSIONS", "manual")   # default: drop responses judged non-members / non-words

resp <- read_csv(file.path(derived_dir, "responses_long_one_word_per_row.csv"),
                 show_col_types = FALSE) |>
  mutate(word_clean = str_squish(word_clean),
         participant_stable_id = as.character(participant_stable_id)) |>   # RIUBU identifier (P001-P192)
  filter(!is.na(word_clean), word_clean != "") |>
  arrange(participant_stable_id, language, category, serial_position) |>
  group_by(participant_stable_id, language, category) |>
  mutate(is_repetition = duplicated(word_clean)) |>
  ungroup()

in_cat_norms <- read_csv(file.path(used_dir, "word_norm_inventory_submitted.csv"), show_col_types = FALSE) |>
  filter(in_category_norms) |>
  distinct(language, category, word_clean) |> mutate(in_category_norms = TRUE)

manual <- read_csv(file.path(data_dir, "manual_en_es.csv"), show_col_types = FALSE)
manual_flag <- manual |>
  filter(is.na(es_equiv) | es_equiv == "") |>
  transmute(language = "ingles", category, word_clean, manual_note = note_or_status)

vegetables <- c(
  # Spanish
  "tomate","patata","lechuga","zanahoria","cebolla","pimiento","pepino","ajo","calabacin","berenjena",
  "brocoli","coliflor","espinaca","espinacas","judia","judias","guisante","guisantes","maiz","champinon",
  "champinones","seta","setas","calabaza","puerro","apio","alcachofa","esparrago","esparragos","rabano",
  "col","repollo","acelga","acelgas","garbanzo","garbanzos","lenteja","lentejas","alubia","alubias","haba","habas",
  "pimiento rojo","pimiento verde","lombarda","remolacha","nabo","boniato","batata","aceituna","aceitunas","oliva",
  # English
  "tomato","potato","lettuce","carrot","onion","pepper","cucumber","garlic","zucchini","courgette","eggplant",
  "aubergine","broccoli","cauliflower","spinach","bean","beans","pea","peas","corn","mushroom","pumpkin",
  "leek","celery","artichoke","asparagus","radish","cabbage","chickpea","lentil","sprout","olive","beet","sweet potato")

types <- resp |>
  group_by(language, category, word_clean) |>
  summarise(n_tokens = n(), n_children = n_distinct(participant_stable_id),
            n_repetition_tokens = sum(is_repetition), .groups = "drop") |>
  left_join(in_cat_norms, by = c("language", "category", "word_clean")) |>
  left_join(manual_flag, by = c("language", "category", "word_clean")) |>
  mutate(in_category_norms = replace_na(in_category_norms, FALSE),
         flag = case_when(
           !is.na(manual_note) ~ "manual_flag",          # manual judgement takes precedence (e.g. salad)
           category == "frutas" & word_clean %in% vegetables ~ "vegetable_in_fruits",
           !in_category_norms ~ "not_in_category_norms",
           TRUE ~ NA_character_))

review <- types |>
  filter(!is.na(flag) | n_repetition_tokens > 0) |>
  mutate(team_decision = "",            # keep / drop / recode:<word>
         team_comment = "") |>
  arrange(factor(flag, c("vegetable_in_fruits", "manual_flag", "not_in_category_norms")),
          language, category, desc(n_tokens))
write_csv(review, file.path(out_dir, "review_repetitions_intrusions.csv"))

drop_flags <- switch(drop_opt,
  vegetables = "vegetable_in_fruits",
  manual     = "manual_flag",
  all        = c("vegetable_in_fruits", "manual_flag"),
  character(0))

clean <- resp |>
  left_join(types |> select(language, category, word_clean, flag),
            by = c("language", "category", "word_clean")) |>
  filter(!is_repetition, !(flag %in% drop_flags)) |>
  group_by(participant_stable_id, language, category) |>
  mutate(serial_position_original = serial_position,
         serial_position = row_number()) |>
  ungroup() |>
  select(-is_repetition)
write_csv(clean, file.path(out_dir, "responses_clean.csv"))

summary_tbl <- tibble(
  item = c("tokens_original", "repetition_tokens_removed", "intrusion_flags_dropped",
           "tokens_clean", "tasks", "types_flag_vegetable_in_fruits", "types_flag_manual",
           "types_flag_not_in_category_norms"),
  value = c(nrow(resp), sum(resp$is_repetition),
            nrow(resp) - sum(resp$is_repetition) - nrow(clean),
            nrow(clean), n_distinct(paste(clean$participant_stable_id, clean$language, clean$category)),
            sum(types$flag == "vegetable_in_fruits", na.rm = TRUE),
            sum(types$flag == "manual_flag", na.rm = TRUE),
            sum(types$flag == "not_in_category_norms", na.rm = TRUE)))
write_csv(summary_tbl, file.path(out_dir, "cleaning_summary.csv"))

# ---- norm coverage on the analysed responses (Table S2) ----------------------
# 01_norms.R attaches norms to every response (9,070 tokens). Coverage is reported
# for the responses that enter the analyses, so that Table S2 refers to the same
# corpus as Table S3 and the models (9,030 tokens with the default drop option).
norm_tok <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE) |>
  semi_join(clean |> select(task_id, serial_position = serial_position_original),
            by = c("task_id", "serial_position"))
stopifnot(nrow(norm_tok) == nrow(clean))
coverage_of <- function(d) summarise(d,
  n_tokens = n(),
  mapped_to_concept = mean(map_source != "unmapped"),
  aoa_alonso = mean(!is.na(aoa_alonso)), freq_subtlex = mean(!is.na(freq_subtlex)),
  fam_moreno = mean(!is.na(fam_moreno)), typ_moreno = mean(!is.na(typ_moreno)),
  aoa_moreno_S1 = mean(!is.na(aoa_moreno)), aoa_native_S2 = mean(!is.na(aoa_native_z)),
  .groups = "drop")
coverage <- bind_rows(
  norm_tok |> group_by(language, category) |> coverage_of(),
  norm_tok |> group_by(language) |> coverage_of() |> mutate(category = "all", .after = language)) |>
  mutate(across(where(is.double) & !n_tokens, \(x) round(x, 3)))
write_csv(coverage, file.path(out_dir, "norms_coverage.csv"))
message("02_clean_corpus.R done (drop option: ", drop_opt, ")")
