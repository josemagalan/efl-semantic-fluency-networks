# =============================================================================
# 00_functions.R  —  Shared helpers for the network scripts
# Network construction and metrics follow network_cooccurrence_analysis.Rmd
# (sections "Construccion de aristas" and "Metricas globales de red"):
#   nodes = normalized words; edges = adjacent responses within a child's
#   sequence, undirected, self-loops dropped; weight = number of children who
#   produced the pair in that condition.
# New: a window option (Goñi et al., 2011) linking responses up to `window`
# positions apart, used in the sensitivity analysis.
# =============================================================================

suppressMessages({library(tidyverse); library(igraph)})

load_clean <- function(out_dir) {
  read_csv(file.path(out_dir, "responses_clean.csv"), show_col_types = FALSE) |>
    mutate(participant_stable_id = as.character(participant_stable_id),
           curso = as.character(curso))
}

# token-level transitions (one row per adjacent pair, or per pair within window)
build_transitions <- function(resp, window = 1) {
  base <- resp |> select(language, curso, category, participant_stable_id, serial_position, word_clean)
  map_dfr(seq_len(window), \(k) {
    base |>
      inner_join(base |> mutate(serial_position = serial_position - k) |> rename(to_raw = word_clean),
                 by = c("language", "curso", "category", "participant_stable_id", "serial_position")) |>
      transmute(language, curso, category, participant_stable_id, lag = k,
                from = pmin(word_clean, to_raw), to = pmax(word_clean, to_raw))
  }) |>
    filter(from != to)
}

# condition-level weighted edges: weight = number of distinct children
condition_edges <- function(trans) {
  trans |>
    distinct(language, curso, category, participant_stable_id, from, to) |>
    count(language, curso, category, from, to, name = "weight")
}

graph_from_edges <- function(e) {
  graph_from_data_frame(e |> select(from, to, weight), directed = FALSE)
}

safe_global_efficiency <- function(g) {
  if (gorder(g) < 2) return(NA_real_)
  d <- distances(g); d <- d[upper.tri(d)]; d <- d[is.finite(d) & d > 0]
  if (!length(d)) NA_real_ else mean(1 / d)
}

# same definitions as graph_global_metrics() in the original Rmd
global_metrics <- function(g, path_metrics = TRUE, louvain_weighted = TRUE) {
  n <- gorder(g); m <- gsize(g)
  comp <- components(g)
  gg <- induced_subgraph(g, which(comp$membership == which.max(comp$csize)))
  lv <- if (n > 1 && m > 0) cluster_louvain(g, weights = if (louvain_weighted) E(g)$weight else NA) else NULL
  tibble(
    n_nodes = n, n_edges = m,
    density = if (n > 1) edge_density(g) else NA_real_,
    mean_degree = if (n > 0) mean(degree(g)) else NA_real_,
    clustering_global = transitivity(g, type = "global"),
    clustering_average_local = transitivity(g, type = "average"),
    modularity_louvain = if (is.null(lv)) NA_real_ else modularity(lv),
    n_communities_louvain = if (is.null(lv)) NA_integer_ else length(unique(membership(lv))),
    giant_component_prop = max(comp$csize) / n,
    aspl_giant = if (path_metrics && gorder(gg) > 1) mean_distance(gg, directed = FALSE) else NA_real_,
    global_efficiency = if (path_metrics) safe_global_efficiency(g) else NA_real_
  )
}

# Louvain is stochastic: report the mean over repeated runs
louvain_repeated <- function(g, reps = 50, weighted = TRUE) {
  q <- replicate(reps, modularity(cluster_louvain(g, weights = if (weighted) E(g)$weight else NA)))
  c(q_mean = mean(q), q_sd = sd(q))
}

cond_key <- function(df) paste(df$language, df$curso, df$category, sep = "|")
