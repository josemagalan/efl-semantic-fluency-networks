# =============================================================================
# 00a_import_riubu.R — from the RIUBU deposit to one response per row
# -----------------------------------------------------------------------------
# Input : data/semantic_fluency.csv (RIUBU deposit, one row per task; responses
#         in production order, comma-separated in `response_sequence`)
# Output: data/derived/responses_long_one_word_per_row.csv
# The split follows the original transcription script: commas separate
# responses, surrounding spaces are trimmed, empty items are dropped, and the
# serial position is the order within the task. `word_clean` is the response
# without accents, in lower case and with single spaces.
# =============================================================================
suppressMessages(library(tidyverse))

data_dir    <- Sys.getenv("SEM2L_DATA", "data")
derived_dir <- Sys.getenv("SEM2L_DERIVED", "data/derived")
dir.create(derived_dir, recursive = TRUE, showWarnings = FALSE)

normalize_text <- function(x) {
  x |> stringi::stri_trans_general("Latin-ASCII") |> str_to_lower() |> str_squish()
}

riubu <- read_csv(file.path(data_dir, "semantic_fluency.csv"), show_col_types = FALSE,
                  col_types = cols(.default = "c", grade = "i", response_count = "i"))
stopifnot(nrow(riubu) == 724, n_distinct(riubu$participant_id) == 192)

responses_long <- riubu |>
  mutate(response_raw = str_replace_all(response_sequence, "\\s*,\\s*", ","),
         response_raw = str_replace_all(response_raw, "\\s+", " ")) |>
  separate_rows(response_raw, sep = ",") |>
  mutate(word_original = na_if(str_trim(response_raw), "")) |>
  filter(!is.na(word_original)) |>
  group_by(task_id) |>
  mutate(serial_position = row_number()) |>
  ungroup() |>
  transmute(
    task_id,
    participant_uid       = participant_id,
    participant_id,
    participant_stable_id = participant_id,
    sexo      = recode(sex, boy = "nino", girl = "nina", .default = NA_character_),
    sexo_code = recode(sex, boy = "1", girl = "2", .default = NA_character_),
    language  = recode(language, Spanish = "espanol", English = "ingles"),
    category  = recode(category, animals = "animales", fruits = "frutas",
                       body_parts = "cuerpo", clothing = "ropa"),
    curso = grade, curso_code = as.character(grade),
    serial_position, word_original,
    word_clean = normalize_text(word_original)
  )

chk <- responses_long |> count(task_id)
stopifnot(nrow(responses_long) == sum(riubu$response_count),
          all(chk$n == riubu$response_count[match(chk$task_id, riubu$task_id)]))
write_csv(responses_long, file.path(derived_dir, "responses_long_one_word_per_row.csv"))
message("00a_import_riubu.R done: ", nrow(responses_long), " responses from ", nrow(riubu), " tasks")
