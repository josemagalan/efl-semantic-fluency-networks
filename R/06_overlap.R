# =============================================================================
# 06_overlap.R  —  L1–L2 conceptual overlap and L1 centrality
# -----------------------------------------------------------------------------
# Same models as network_cooccurrence_analysis.Rmd ("Cross-language
# lexical-conceptual overlap"):
#   unit = Spanish concept x grade x category present in the Spanish network;
#   presence model  : appears_in_L2 ~ centrality_z + L1 producers_z + grade + category (logit)
#   count model     : cbind(L2 producers, non-producers) ~ same (quasibinomial)
# Changes from the original analysis:
#   * cleaned corpus (repetitions removed);
#   * each English word maps to ONE Spanish concept (the candidate most Spanish
#     children produced; 01_norms.R), the same map as networks and communities;
#   * English -> Spanish concept map now also uses the hand-coded dictionary
#     (manual_en_es.csv). The submitted map used only the translation pairs of
#     the norm files, so frequent English words without a pair there
#     (feet, carrot, potato, teeth, toe, lettuce, onion…) counted as
#     "not produced in English";
#   * extra model adding concept-level lexical controls (AoA, frequency,
#     typicality; harmonized norms), as the Discussion suggests centrality may
#     partly reflect item-level availability;
#   * window option (SEM2L_WINDOW = 2) for the Goñi-style sensitivity check;
#   * sensitivity adding the L1 lexical availability index as a control.
# Inputs : outputs/responses_clean.csv, norms_token_level.csv
# Outputs: outputs/overlap_*.csv
# =============================================================================

source(file.path(Sys.getenv("SEM2L_REV", "R"), "00_functions.R"))
suppressMessages(library(parameters))
out_dir <- Sys.getenv("SEM2L_OUT", "outputs")
window  <- as.integer(Sys.getenv("SEM2L_WINDOW", "1"))
tag     <- if (window == 1) "" else paste0("_window", window)
set.seed(20261214)   # eigen_centrality() starts ARPACK from a random vector: fix it so results do not depend on what ran before

clean <- load_clean(out_dir)
edges <- condition_edges(build_transitions(clean, window))

norms <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE)
cmap <- norms |>
  distinct(language, category, word_clean, concept_es) |>
  filter(!is.na(concept_es)) |>
  rename(concept = concept_es)          # one concept per word (01_norms.R)
concept_norms <- norms |>
  filter(language == "espanol") |>
  distinct(category, concept = concept_es, aoa_alonso, freq_subtlex, typ_moreno) |>
  filter(!is.na(concept)) |>
  distinct(category, concept, .keep_all = TRUE)

node_metrics <- function(e) {
  g <- graph_from_edges(e)
  tibble(name = V(g)$name, degree = degree(g), strength = strength(g),
         eigenvector = eigen_centrality(g, weights = E(g)$weight)$vector,
         pagerank = page_rank(g, weights = E(g)$weight)$vector,
         betweenness = betweenness(g, weights = NA, normalized = TRUE),
         closeness = closeness(g, weights = NA, normalized = TRUE),
         coreness = coreness(g))
}
es_nodes <- edges |> filter(language == "espanol") |>
  group_by(curso, category) |> group_modify(\(e, k) node_metrics(e)) |> ungroup()

producers_es <- clean |> filter(language == "espanol") |>
  group_by(curso, category, name = word_clean) |>
  summarise(participant_count_es = n_distinct(participant_stable_id), .groups = "drop")

en_den <- clean |> filter(language == "ingles") |>
  distinct(curso, category, participant_stable_id) |> count(curso, category, name = "n_l2_possible")
en_prod <- clean |> filter(language == "ingles") |>
  inner_join(cmap |> filter(language == "ingles") |> select(category, word_clean, concept),
             by = c("category", "word_clean"), relationship = "many-to-many") |>
  group_by(curso, category, concept) |>
  summarise(n_l2_producers = n_distinct(participant_stable_id), .groups = "drop")

es_concepts <- es_nodes |>
  left_join(producers_es, by = c("curso", "category", "name")) |>
  inner_join(cmap |> filter(language == "espanol") |> select(category, name = word_clean, concept),
             by = c("category", "name"), relationship = "many-to-many") |>
  group_by(curso, category, concept) |>                       # Spanish variants of one concept
  summarise(across(c(degree, strength, participant_count_es), sum),
            across(c(eigenvector, pagerank, coreness, closeness, betweenness), max), .groups = "drop")

ov <- es_concepts |>
  left_join(en_den, by = c("curso", "category")) |>
  left_join(en_prod, by = c("curso", "category", "concept")) |>
  left_join(concept_norms, by = c("category", "concept")) |>
  mutate(n_l2_producers = replace_na(n_l2_producers, 0L),
         n_l2_nonproducers = pmax(n_l2_possible - n_l2_producers, 0L),
         appears_in_L2 = n_l2_producers > 0) |>
  group_by(curso, category) |>
  mutate(strength_z = as.numeric(scale(log1p(strength))),
         degree_z = as.numeric(scale(log1p(degree))),
         eigenvector_z = as.numeric(scale(eigenvector)),
         pagerank_z = as.numeric(scale(pagerank)),
         coreness_z = as.numeric(scale(coreness)),
         closeness_z = as.numeric(scale(closeness)),
         betweenness_z = as.numeric(scale(log1p(betweenness))),
         producers_z = as.numeric(scale(log1p(participant_count_es)))) |>
  ungroup() |>
  mutate(curso = factor(curso), category = factor(category))
write_csv(ov, file.path(out_dir, paste0("overlap_concepts", tag, ".csv")))

overlap_summary <- ov |>
  group_by(curso, category) |>
  summarise(n_spanish_concepts = n(), n_in_L2 = sum(appears_in_L2), prop_in_L2 = mean(appears_in_L2),
            mean_strength_shared = mean(strength[appears_in_L2]),
            mean_strength_not_shared = mean(strength[!appears_in_L2]), .groups = "drop")
write_csv(overlap_summary, file.path(out_dir, paste0("overlap_summary", tag, ".csv")))

specs <- c("strength_z", "degree_z", "eigenvector_z", "pagerank_z", "coreness_z", "closeness_z", "betweenness_z")
fit <- function(cent, outcome, lexical = FALSE) {
  dd <- ov |> filter(!is.na(.data[[cent]]), !is.na(producers_z))
  rhs <- paste(cent, "+ producers_z + curso + category")
  if (lexical) {
    dd <- dd |> filter(!is.na(aoa_alonso), !is.na(freq_subtlex), !is.na(typ_moreno)) |>
      mutate(aoa_s = as.numeric(scale(aoa_alonso)), freq_s = as.numeric(scale(freq_subtlex)),
             typ_s = as.numeric(scale(typ_moreno)))
    rhs <- paste(rhs, "+ aoa_s + freq_s + typ_s")
  }
  m <- if (outcome == "presence") glm(as.formula(paste("appears_in_L2 ~", rhs)), binomial, dd)
       else glm(as.formula(paste("cbind(n_l2_producers, n_l2_nonproducers) ~", rhs)), quasibinomial, dd)
  model_parameters(m, exponentiate = TRUE, ci = 0.95) |> as_tibble() |>
    filter(Parameter == cent) |>
    mutate(centrality = cent, outcome = outcome, lexical_controls = lexical, n = nobs(m))
}
res <- expand_grid(centrality = specs, outcome = c("presence", "count"), lexical = c(FALSE, TRUE)) |>
  pmap_dfr(\(centrality, outcome, lexical) fit(centrality, outcome, lexical)) |>
  select(centrality, outcome, lexical_controls, n, OR = Coefficient, CI_low, CI_high, p)
write_csv(res, file.path(out_dir, paste0("overlap_centrality_models", tag, ".csv")))

# ---- sensitivity: L1 lexical availability (position-weighted) ------------------------
# Lexical availability index of each Spanish concept in its grade x category
# (Lopez Chavez & Strassburger, 1991): sum over positions i of
# exp(-2.3 (i - 1) / (n - 1)) x f_i / I, where f_i = children who produced the
# concept at position i, n = last position reached and I = children with the
# Spanish task. Each child counts once per concept, at its first position.
# Added as a further control: does L1 centrality predict L2 production beyond
# how readily and how early children produce the concept in Spanish?
avail <- clean |> filter(language == "espanol") |>
  inner_join(cmap |> filter(language == "espanol") |> select(category, word_clean, concept),
             by = c("category", "word_clean"), relationship = "many-to-many") |>
  group_by(curso, category, participant_stable_id, concept) |>
  summarise(pos = min(serial_position), .groups = "drop") |>
  group_by(curso, category) |>
  mutate(n_pos = max(pos), n_inf = n_distinct(participant_stable_id)) |>
  group_by(curso, category, concept) |>
  summarise(availability = sum(exp(-2.3 * (pos - 1) / (first(n_pos) - 1))) / first(n_inf), .groups = "drop")
ov_av <- ov |>
  left_join(avail |> mutate(curso = factor(curso, levels = levels(ov$curso))), by = c("curso", "category", "concept")) |>
  group_by(curso, category) |> mutate(availability_z = as.numeric(scale(availability))) |> ungroup()
fit_av <- function(cent, outcome, controls) {
  dd <- ov_av |> filter(!is.na(.data[[cent]]), !is.na(producers_z), !is.na(availability_z))
  rhs <- paste(cent, "+", controls, "+ curso + category")
  m <- if (outcome == "presence") glm(as.formula(paste("appears_in_L2 ~", rhs)), binomial, dd)
       else glm(as.formula(paste("cbind(n_l2_producers, n_l2_nonproducers) ~", rhs)), quasibinomial, dd)
  model_parameters(m, exponentiate = TRUE, ci = 0.95) |> as_tibble() |>
    filter(Parameter == cent) |>
    mutate(centrality = cent, outcome = outcome, controls = controls, n = nobs(m),
           r_centrality_availability = cor(dd[[cent]], dd$availability_z))
}
res_av <- expand_grid(centrality = specs, outcome = c("presence", "count"),
                      controls = c("producers_z", "producers_z + availability_z", "availability_z")) |>
  pmap_dfr(\(centrality, outcome, controls) fit_av(centrality, outcome, controls)) |>
  select(centrality, outcome, controls, n, OR = Coefficient, CI_low, CI_high, p, r_centrality_availability)
write_csv(res_av, file.path(out_dir, paste0("overlap_centrality_models_availability", tag, ".csv")))
message("06_overlap.R done (window = ", window, ")")
