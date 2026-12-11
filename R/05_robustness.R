# =============================================================================
# 05_robustness.R  —  Transition-matched and participant-matched robustness
# -----------------------------------------------------------------------------
# Same two procedures as network_cooccurrence_analysis.Rmd ("Robustness
# analysis"), re-run on the cleaned corpus with B = 1000 iterations (was 100),
# reporting modularity and the participant-level resampling as well.
#   * transition-matched: within grade x category, sample (without replacement)
#     as many transitions from each language as the language with fewer has;
#     edge weight = number of sampled transitions (as in the original);
#   * participant-matched: sample the same number of complete children's
#     sequences in both languages; edge weight = number of children (as in
#     the original).
# Inputs : outputs/responses_clean.csv
# Outputs: outputs/robust_*_iterations.csv, robust_*_summary.csv,
#          robust_language_contrasts.csv
# =============================================================================

source(file.path(Sys.getenv("SEM2L_REV", "R"), "00_functions.R"))
out_dir <- Sys.getenv("SEM2L_OUT", "outputs")
B <- as.integer(Sys.getenv("SEM2L_B_ROBUST", "1000"))
set.seed(20261212)

trans <- build_transitions(load_clean(out_dir), 1)

metrics_from_pairs <- function(from, to, w) {
  g <- graph_from_data_frame(data.frame(from = from, to = to, weight = w), directed = FALSE)
  global_metrics(g, path_metrics = FALSE)
}

cells <- trans |> distinct(curso, category)
run_cell <- function(curso, category) {
  tc <- trans |> filter(curso == !!curso, category == !!category)
  by_lang <- split(tc, tc$language)
  n_tr  <- min(map_int(by_lang, nrow))
  n_par <- min(map_int(by_lang, \(x) n_distinct(x$participant_stable_id)))
  map_dfr(names(by_lang), \(lang) {
    x <- by_lang[[lang]]
    ids <- unique(x$participant_stable_id)
    key <- paste(x$from, x$to, sep = "\t")
    map_dfr(seq_len(B), \(b) {
      # transition-matched
      i <- sample.int(nrow(x), n_tr)
      tab <- table(key[i]); pr <- do.call(rbind, strsplit(names(tab), "\t"))
      mt <- metrics_from_pairs(pr[, 1], pr[, 2], as.numeric(tab)) |> mutate(procedure = "transition_matched")
      # participant-matched
      sid <- sample(ids, n_par)
      xs <- x[x$participant_stable_id %in% sid, ]
      u <- unique(data.frame(p = xs$participant_stable_id, k = paste(xs$from, xs$to, sep = "\t")))
      tab2 <- table(u$k); pr2 <- do.call(rbind, strsplit(names(tab2), "\t"))
      mp <- metrics_from_pairs(pr2[, 1], pr2[, 2], as.numeric(tab2)) |>
        mutate(procedure = "participant_matched", n_sampled_transitions = nrow(xs))
      bind_rows(mt |> mutate(n_sampled_transitions = n_tr), mp) |>
        mutate(iteration = b)
    }) |> mutate(language = lang, curso = curso, category = category,
                 n_matched_transitions = n_tr, n_matched_children = n_par)
  })
}
it <- pmap_dfr(cells, run_cell)
write_csv(it, file.path(out_dir, "robust_iterations.csv"))

summ <- it |>
  group_by(procedure, language, curso, category) |>
  summarise(across(c(n_nodes, n_edges, density, mean_degree, clustering_average_local,
                     modularity_louvain, n_communities_louvain),
                   list(mean = mean, sd = sd), .names = "{.col}_{.fn}"), .groups = "drop")
write_csv(summ, file.path(out_dir, "robust_summary.csv"))

# Language difference per iteration, averaged over the 12 cells, with the
# 2.5–97.5% range across iterations (an interval for the resampling, not a test)
contr <- it |>
  select(procedure, iteration, curso, category, language, n_nodes, n_edges, density,
         clustering_average_local, modularity_louvain) |>
  pivot_longer(n_nodes:modularity_louvain, names_to = "metric") |>
  pivot_wider(names_from = language, values_from = value) |>
  mutate(diff_es_minus_en = espanol - ingles) |>
  group_by(procedure, metric, iteration) |>
  summarise(espanol = mean(espanol), ingles = mean(ingles), diff = mean(diff_es_minus_en),
            cells_es_greater = sum(diff_es_minus_en > 0), .groups = "drop") |>
  group_by(procedure, metric) |>
  summarise(espanol_mean = mean(espanol), ingles_mean = mean(ingles),
            diff_mean = mean(diff), diff_lo = quantile(diff, .025), diff_hi = quantile(diff, .975),
            prop_iter_diff_positive = mean(diff > 0),
            mean_cells_es_greater_of_12 = mean(cells_es_greater), .groups = "drop")
write_csv(contr, file.path(out_dir, "robust_language_contrasts.csv"))
message("05_robustness.R done, B = ", B)
