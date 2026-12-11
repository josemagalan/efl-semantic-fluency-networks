# =============================================================================
# 03_models.R  —  Productivity, lexical properties and serial dynamics
# -----------------------------------------------------------------------------
# Same model specifications as network_cooccurrence_analysis.Rmd (sections
# "Lexical productivity", "Lexical profile", "Serial dynamics"), now run on
#   * the cleaned corpus (02_clean_corpus.R: within-task repetitions removed)
#   * harmonized norms (01_norms.R)
# and with full reporting (fixed + random effects, null terms,
# ICC, individual variation).
#
# Outcomes of the serial / lexical models:
#   aoa_alonso   PRIMARY AoA (Alonso 2015, years, concept-level both languages)
#   freq_subtlex PRIMARY frequency (SUBTLEX-ESP log, concept-level)
#   fam_moreno, typ_moreno  PRIMARY familiarity / typicality (Moreno 2014, concept-level)
#   aoa_moreno   S1 sensitivity (Moreno AoA, concept-level)
#   aoa_native_z S2 sensitivity (Alonso for Spanish words, Glasgow for English words, z)
#   aoa_submitted  AoA exactly as in the submitted inventory (mixed scales), for comparison
#
# Inputs : outputs/responses_clean.csv, norms_token_level.csv,
#          data/norms_used/word_norm_inventory_submitted.csv
# Outputs: outputs/models_*.csv
# =============================================================================

suppressMessages({library(tidyverse); library(lme4); library(emmeans); library(parameters); library(performance)})
emm_options(lmer.df = "asymptotic")
used_dir <- Sys.getenv("SEM2L_NORMS_USED", "data/norms_used")
out_dir  <- Sys.getenv("SEM2L_OUT",  "outputs")

safe_lmer <- function(formula, data) {                  # as in the original Rmd
  lmer(formula, data = data,
       control = lmerControl(optimizer = "bobyqa", check.conv.singular = "ignore"))
}

clean <- read_csv(file.path(out_dir, "responses_clean.csv"), show_col_types = FALSE) |>
  mutate(language = factor(language, c("espanol", "ingles")),
         curso = factor(curso, c("4", "5", "6")),
         category = factor(category, c("animales", "frutas", "cuerpo", "ropa")),
         sex = factor(sexo),
         participant_stable_id = as.character(participant_stable_id),
         serial_position_10 = serial_position / 10,
         word_item_id = paste(language, category, word_clean, sep = "::"))

word_norms <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE) |>
  distinct(language, category, word_clean, aoa_alonso, freq_subtlex, fam_moreno, typ_moreno,
           aoa_moreno, aoa_native_z)
submitted <- read_csv(file.path(used_dir, "word_norm_inventory_submitted.csv"), show_col_types = FALSE) |>
  select(language, category, word_clean, aoa_submitted)

d <- clean |>
  left_join(word_norms |> mutate(across(c(language, category), as.character)),
            by = c("language", "category", "word_clean")) |>
  left_join(submitted, by = c("language", "category", "word_clean"))
stopifnot(nrow(d) == nrow(clean))

# ---- 1. Productivity -----------------------------------------------------------------
task <- d |>
  group_by(participant_stable_id, curso, sex, language, category) |>
  summarise(n_valid = n(), .groups = "drop")      # repetitions already removed

# Reference model with every two-way interaction, so that the likelihood-ratio test
# isolates the language x grade x category terms (6 df).
m_prod2  <- safe_lmer(n_valid ~ (language + curso + category)^2 + sex + (1 | participant_stable_id), task)
m_prod3  <- safe_lmer(n_valid ~ language * curso * category + sex + (1 | participant_stable_id), task)
prod_lrt <- anova(m_prod2, m_prod3)               # test of the 3-way terms (reported even if null)
m_prod   <- m_prod3                               # reported model: Table S4, contrasts, ICC

# Spanish - English contrasts from the full model: by grade and by category
# (averaged over the other factor) and in each grade x category cell.
prod_emm <- list(curso = emmeans(m_prod, ~ language | curso),
                 category = emmeans(m_prod, ~ language | category),
                 cell = emmeans(m_prod, ~ language | curso * category))
prod_contr  <- imap_dfr(prod_emm, \(e, b) e |> contrast("pairwise") |> confint() |> as_tibble() |> mutate(by = b))
prod_tests  <- imap_dfr(prod_emm, \(e, b) e |> contrast("pairwise") |> as_tibble() |> mutate(by = b))
prod_params <- model_parameters(m_prod, effects = "all", ci = 0.95) |> as_tibble()
prod_icc    <- performance::icc(m_prod)

# individual variation: children with both languages, mean ES minus mean EN
indiv <- task |>
  group_by(participant_stable_id, curso, language) |>
  summarise(m = mean(n_valid), .groups = "drop") |>
  pivot_wider(names_from = language, values_from = m) |>
  filter(!is.na(espanol), !is.na(ingles)) |>
  mutate(diff = espanol - ingles)
indiv_summary <- indiv |>
  group_by(curso) |>
  summarise(n_children = n(), mean_diff = mean(diff), sd_diff = sd(diff),
            min_diff = min(diff), max_diff = max(diff),
            pct_es_greater = mean(diff > 0), pct_en_greater = mean(diff < 0),
            sd_es = sd(espanol), sd_en = sd(ingles), .groups = "drop")

write_csv(task, file.path(out_dir, "models_task_productivity.csv"))
write_csv(prod_params, file.path(out_dir, "models_productivity_parameters_full.csv"))
write_csv(left_join(prod_tests, prod_contr |> select(contrast, curso, category, by, asymp.LCL, asymp.UCL),
                    by = c("contrast", "curso", "category", "by")),
          file.path(out_dir, "models_productivity_contrasts.csv"))
write_csv(as_tibble(prod_lrt, rownames = "model"), file.path(out_dir, "models_productivity_threeway_LRT.csv"))
write_csv(tibble(icc_adjusted = prod_icc$ICC_adjusted, icc_unadjusted = prod_icc$ICC_unadjusted),
          file.path(out_dir, "models_productivity_icc.csv"))
write_csv(indiv_summary, file.path(out_dir, "models_individual_variation.csv"))

# ---- 2. Serial dynamics -----------------------------------------------------------------
fit_serial <- function(data, outcome) {                 # as in the original Rmd
  md <- data |> filter(!is.na(.data[[outcome]]), serial_position <= 30)
  f_rs <- as.formula(paste0(outcome, " ~ language * curso * serial_position_10 + language * category + sex + (1 + serial_position_10 | participant_stable_id)"))
  f_ri <- as.formula(paste0(outcome, " ~ language * curso * serial_position_10 + language * category + sex + (1 | participant_stable_id)"))
  m <- try(safe_lmer(f_rs, md), silent = TRUE)
  if (inherits(m, "try-error") || isSingular(m, tol = 1e-4)) m <- safe_lmer(f_ri, md)
  m
}
outcomes <- tribble(
  ~outcome, ~label, ~role,
  "aoa_alonso",    "AoA (Alonso, years)",              "primary",
  "freq_subtlex",  "Frequency (SUBTLEX-ESP log)",      "primary",
  "fam_moreno",    "Familiarity (Moreno)",             "primary",
  "typ_moreno",    "Typicality (Moreno)",              "primary",
  "aoa_moreno",    "AoA (Moreno, 1-7)",                "S1",
  "aoa_native_z",  "AoA (native norms, z)",            "S2",
  "aoa_submitted", "AoA as submitted (mixed scales)",  "submitted")

serial <- outcomes |>
  mutate(model = map(outcome, \(o) fit_serial(d, o)),
         random = map_chr(model, \(m) if (any(grepl("serial_position_10", names(VarCorr(m)$participant_stable_id[1, ])))) "slope" else "intercept"),
         n_tokens = map_int(model, \(m) nobs(m)),
         params = map(model, \(m) model_parameters(m, effects = "all", ci = 0.95) |> as_tibble()),
         slopes = map(model, \(m) emtrends(m, ~ language | curso, var = "serial_position_10") |>
                        contrast("pairwise") |> as_tibble()))

serial_slopes <- serial |> select(outcome, label, role, random, n_tokens, slopes) |> unnest(slopes)
serial_params <- serial |> select(outcome, label, role, params) |> unnest(params)
write_csv(serial_slopes, file.path(out_dir, "models_serial_slope_contrasts.csv"))

# Pooled over grades (Table S7, "All"): the language x grade x position terms are
# not significant, so the overall Spanish - English slope difference is reported.
serial_pooled <- serial |>
  mutate(slopes = map(model, \(m) emtrends(m, ~ language, var = "serial_position_10") |>
                        contrast("pairwise") |> as_tibble())) |>
  select(outcome, label, role, random, n_tokens, slopes) |> unnest(slopes)
write_csv(serial_pooled, file.path(out_dir, "models_serial_slope_contrasts_pooled.csv"))
write_csv(serial_params, file.path(out_dir, "models_serial_parameters_full.csv"))

# ---- 3. Lexical profile (language differences in word properties) -------------------------
fit_lex <- function(data, outcome) {                    # as in the original Rmd
  f <- as.formula(paste0(outcome, " ~ language * curso + language * category + serial_position + sex + (1 | participant_stable_id) + (1 | word_item_id)"))
  safe_lmer(f, data |> filter(!is.na(.data[[outcome]])))
}
lex <- outcomes |>
  mutate(model = map(outcome, \(o) fit_lex(d, o)),
         overall = map(model, \(m) emmeans(m, ~ language) |> contrast("pairwise") |> as_tibble()),
         params  = map(model, \(m) model_parameters(m, effects = "all", ci = 0.95) |> as_tibble()))
write_csv(lex |> select(outcome, label, role, overall) |> unnest(overall),
          file.path(out_dir, "models_lexical_language_contrasts.csv"))
write_csv(lex |> select(outcome, label, role, params) |> unnest(params),
          file.path(out_dir, "models_lexical_parameters_full.csv"))

# The submitted specification above includes a random intercept for word while the
# outcome is constant within word: the residual variance collapses (sigma ~ 1e-7) and
# the fit does not converge. It is kept ONLY as a diagnostic (Table S9 note).
lex_diag <- lex |> transmute(outcome, role,
  sigma   = map_dbl(model, sigma),
  word_sd = map_dbl(model, \(m) attr(VarCorr(m)$word_item_id, "stddev")),
  conv_msg = map_chr(model, \(m) gsub("\n", " ", paste(m@optinfo$conv$lme4$messages, collapse = "; "))))
write_csv(lex_diag, file.path(out_dir, "models_lexical_submitted_spec_diagnostics.csv"))

# Two identifiable specifications (Table S9):
#   A: response tokens, random intercept for child only;
#   B: word types, each word once per language x grade x category (OLS).
lex_tok <- function(o) {
  dd <- d[!is.na(d[[o]]), ]
  m <- safe_lmer(as.formula(paste0(o, " ~ language * curso + language * category + serial_position + sex + (1 | participant_stable_id)")), dd)
  emmeans(m, ~ language) |> contrast("pairwise") |> as_tibble()
}
lex_typ <- function(o) {
  w <- d[!is.na(d[[o]]), ] |> group_by(language, curso, category, word_clean) |>
    summarise(y = first(.data[[o]]), .groups = "drop")
  m <- lm(y ~ language * curso + language * category, data = w)
  emmeans(m, ~ language) |> contrast("pairwise") |> as_tibble()
}
lex_specs <- bind_rows(
  map_dfr(outcomes$outcome, \(o) lex_tok(o) |> mutate(outcome = o, spec = "A tokens, participant RE")),
  map_dfr(outcomes$outcome, \(o) lex_typ(o) |> mutate(outcome = o, spec = "B word types x grade x category"))) |>
  left_join(outcomes |> select(outcome, role), by = "outcome") |>
  select(spec, role, outcome, estimate, SE, df, t.ratio = any_of("t.ratio"), z.ratio = any_of("z.ratio"), p.value)
write_csv(lex_specs, file.path(out_dir, "models_lexical_language_contrasts_specs.csv"))

message("03_models.R done")
