# =============================================================================
# 04_networks.R  —  Network size: node-matched comparisons and null models
# -----------------------------------------------------------------------------
# Metrics from networks with different numbers of nodes are not directly
# comparable; transition matching equalizes data volume but not node count.
#
# This script, on the cleaned corpus (02_clean_corpus.R), computes for each of
# the 24 language x grade x category transition networks:
#   (1) observed metrics (definitions as in the original Rmd), with Louvain
#       modularity averaged over repeated runs;
#   (2) null-model normalization: degree-preserving rewiring (B_NULL graphs)
#       and Erdős–Rényi G(n, m) graphs -> C/C_rand, L/L_rand, small-world sigma,
#       and Q relative to its degree-preserving null (Q - mean Q_null, z);
#   (3) equal node sets: Spanish and English graphs contracted to Spanish
#       concepts and restricted to the concepts produced in BOTH languages in
#       that grade x category (identical node sets);
#   (4) node-matched subsampling: whole Spanish sequences are added in random
#       order until the Spanish network reaches the English node count
#       (B_NODE iterations); reports the transitions/children this takes;
#   (5) accumulation (rarefaction) curves: distinct nodes as a function of
#       transitions, children added in random order (B_ACC permutations).
#
# Inputs : outputs/responses_clean.csv, norms_token_level.csv
# Outputs: outputs/net_*.csv
# Env    : SEM2L_WINDOW (default 1 = adjacent transitions; 2 = window sensitivity)
# =============================================================================

source(file.path(Sys.getenv("SEM2L_REV", "R"), "00_functions.R"))
out_dir <- Sys.getenv("SEM2L_OUT", "outputs")
window  <- as.integer(Sys.getenv("SEM2L_WINDOW", "1"))
B_NULL  <- as.integer(Sys.getenv("SEM2L_B_NULL", "1000"))
B_NODE  <- as.integer(Sys.getenv("SEM2L_B_NODE", "1000"))
B_ACC   <- as.integer(Sys.getenv("SEM2L_B_ACC",  "200"))
tag     <- if (window == 1) "" else paste0("_window", window)
set.seed(20261211)

clean <- load_clean(out_dir)
trans <- build_transitions(clean, window)
edges <- condition_edges(trans)
conds <- edges |> distinct(language, curso, category)
graphs <- conds |>
  mutate(g = pmap(list(language, curso, category), \(l, c, k)
    graph_from_edges(edges |> filter(language == l, curso == c, category == k))))

# ---- (1) observed ---------------------------------------------------------------------
observed <- graphs |>
  mutate(m = map(g, global_metrics),
         q_rep = map(g, \(x) louvain_repeated(x, reps = 50, weighted = TRUE))) |>
  unnest(m) |>
  mutate(q_weighted_mean50 = map_dbl(q_rep, "q_mean"), q_weighted_sd50 = map_dbl(q_rep, "q_sd")) |>
  select(-g, -q_rep)
write_csv(observed, file.path(out_dir, paste0("net_observed_metrics", tag, ".csv")))

# ---- (2) null models -------------------------------------------------------------------
null_one <- function(g, B) {
  gu <- simplify(as_undirected(g), remove.multiple = TRUE, edge.attr.comb = "ignore")
  if ("weight" %in% edge_attr_names(gu)) gu <- delete_edge_attr(gu, "weight")
  n <- gorder(gu); m <- gsize(gu)
  giant_aspl <- function(x) { cp <- components(x); mean_distance(induced_subgraph(x, which(cp$membership == which.max(cp$csize)))) }
  obs <- c(C = transitivity(gu, "global"), Cl = transitivity(gu, "average"), L = giant_aspl(gu),
           Q = mean(replicate(20, modularity(cluster_louvain(gu)))))
  rw <- t(replicate(B, {
    r <- rewire(gu, keeping_degseq(niter = 10 * m))
    c(C = transitivity(r, "global"), Cl = transitivity(r, "average"), L = giant_aspl(r),
      Q = modularity(cluster_louvain(r)))
  }))
  er <- t(replicate(B, {
    r <- sample_gnm(n, m)
    c(C = transitivity(r, "global"), L = giant_aspl(r))
  }))
  tibble(
    C_obs = obs["C"], Cl_obs = obs["Cl"], L_obs = obs["L"], Q_unweighted_obs = obs["Q"],
    C_rewired = mean(rw[, "C"]), L_rewired = mean(rw[, "L"]), Q_rewired_mean = mean(rw[, "Q"]), Q_rewired_sd = sd(rw[, "Q"]),
    C_er = mean(er[, "C"], na.rm = TRUE), L_er = mean(er[, "L"], na.rm = TRUE),
    C_ratio_rewired = obs["C"] / mean(rw[, "C"]),
    C_ratio_er = obs["C"] / mean(er[, "C"], na.rm = TRUE),
    L_ratio_er = obs["L"] / mean(er[, "L"], na.rm = TRUE),
    small_world_sigma = (obs["C"] / mean(er[, "C"], na.rm = TRUE)) / (obs["L"] / mean(er[, "L"], na.rm = TRUE)),
    Q_excess = obs["Q"] - mean(rw[, "Q"]),
    Q_z = (obs["Q"] - mean(rw[, "Q"])) / sd(rw[, "Q"]),
    B = B)
}
nulls <- graphs |> mutate(res = map(g, \(x) null_one(x, B_NULL))) |> select(-g) |> unnest(res)
write_csv(nulls, file.path(out_dir, paste0("net_null_models", tag, ".csv")))

# ---- (3) identical node sets: shared concepts --------------------------------------------
cmap <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE) |>
  distinct(language, category, word_clean, concept_es) |>
  mutate(concept = concept_es) |>   # one concept per word (01_norms.R)
  filter(!is.na(concept)) |>
  distinct(language, category, word_clean, .keep_all = TRUE)

concept_edges <- edges |>
  left_join(cmap |> select(language, category, from = word_clean, cf = concept), by = c("language", "category", "from")) |>
  left_join(cmap |> select(language, category, to = word_clean, ct = concept), by = c("language", "category", "to")) |>
  filter(!is.na(cf), !is.na(ct), cf != ct) |>
  transmute(language, curso, category, from = pmin(cf, ct), to = pmax(cf, ct), weight) |>
  group_by(language, curso, category, from, to) |> summarise(weight = sum(weight), .groups = "drop")

shared <- concept_edges |>
  pivot_longer(c(from, to), values_to = "concept") |>
  distinct(language, curso, category, concept) |>
  group_by(curso, category, concept) |> filter(n_distinct(language) == 2) |> ungroup() |>
  distinct(curso, category, concept)

shared_metrics <- concept_edges |>
  semi_join(shared, by = c("curso", "category", "from" = "concept")) |>
  semi_join(shared, by = c("curso", "category", "to" = "concept")) |>
  group_by(language, curso, category) |>
  group_modify(\(e, key) {
    s <- shared |> filter(curso == key$curso, category == key$category) |> pull(concept)
    g <- graph_from_data_frame(e, directed = FALSE, vertices = tibble(name = s))   # same vertex set
    global_metrics(g) |> mutate(n_shared_concepts = length(s),
                                q_weighted_mean50 = louvain_repeated(g, 50)["q_mean"])
  }) |> ungroup()
write_csv(shared_metrics, file.path(out_dir, paste0("net_shared_concepts_metrics", tag, ".csv")))

# ---- (4) node-matched subsampling of Spanish sequences ------------------------------------
node_matched <- conds |> filter(language == "ingles") |> select(curso, category) |>
  pmap_dfr(\(curso, category) {
    en_n <- observed |> filter(language == "ingles", curso == !!curso, category == !!category) |> pull(n_nodes)
    en_tr <- trans |> filter(language == "ingles", curso == !!curso, category == !!category)
    es_tr <- trans |> filter(language == "espanol", curso == !!curso, category == !!category)
    ids <- unique(es_tr$participant_stable_id)
    words_by_id <- split(c(es_tr$from, es_tr$to), c(es_tr$participant_stable_id, es_tr$participant_stable_id))
    map_dfr(seq_len(B_NODE), \(b) {
      ord <- sample(ids); seen <- character(0); k <- 0
      while (length(seen) < en_n && k < length(ord)) { k <- k + 1; seen <- union(seen, words_by_id[[ord[k]]]) }
      sub <- es_tr |> filter(participant_stable_id %in% ord[seq_len(k)])
      g <- graph_from_edges(condition_edges(sub))
      global_metrics(g) |> mutate(iteration = b, children_used = k, transitions_used = nrow(sub))
    }) |>
      mutate(curso = curso, category = category, en_nodes = en_n,
             en_children = n_distinct(en_tr$participant_stable_id), en_transitions = nrow(en_tr),
             es_children_total = length(ids), es_transitions_total = nrow(es_tr))
  })
write_csv(node_matched, file.path(out_dir, paste0("net_node_matched_iterations", tag, ".csv")))
node_matched_summary <- node_matched |>
  group_by(curso, category, en_nodes, en_children, en_transitions, es_children_total, es_transitions_total) |>
  summarise(across(c(n_nodes, n_edges, density, mean_degree, clustering_global, clustering_average_local,
                     modularity_louvain, aspl_giant, children_used, transitions_used),
                   list(mean = \(x) mean(x, na.rm = TRUE), sd = \(x) sd(x, na.rm = TRUE))), .groups = "drop")
write_csv(node_matched_summary, file.path(out_dir, paste0("net_node_matched_summary", tag, ".csv")))

# ---- (5) accumulation curves ------------------------------------------------------------------
accum <- conds |> pmap_dfr(\(language, curso, category) {
  tr <- trans |> filter(language == !!language, curso == !!curso, category == !!category)
  by_id <- split(tr, tr$participant_stable_id)
  map_dfr(seq_len(B_ACC), \(b) {
    ord <- sample(names(by_id)); seen <- character(0); ntr <- 0
    map_dfr(seq_along(ord), \(i) {
      x <- by_id[[ord[i]]]; seen <<- union(seen, c(x$from, x$to)); ntr <<- ntr + nrow(x)
      tibble(perm = b, children = i, transitions = ntr, nodes = length(seen))
    })
  }) |> mutate(language = language, curso = curso, category = category)
})
grid <- accum |>
  group_by(language, curso, category) |>
  group_modify(\(a, key) {
    maxt <- min(a |> group_by(perm) |> summarise(t = max(transitions)) |> pull(t))
    tt <- seq(10, maxt, by = 10)
    map_dfr(tt, \(t) {
      v <- a |> group_by(perm) |> summarise(n = max(c(0, nodes[transitions <= t])), .groups = "drop") |> pull(n)
      tibble(transitions = t, nodes_mean = mean(v), nodes_lo = quantile(v, .025), nodes_hi = quantile(v, .975))
    })
  }) |> ungroup()
write_csv(grid, file.path(out_dir, paste0("net_accumulation_curves", tag, ".csv")))

# Distinct words at the largest number of transitions reached by both languages
# (Table S13 and text: "1.8 times more distinct words at equal transitions").
at_equal <- grid |>
  group_by(curso, category) |>
  mutate(t_common = min(max(transitions[language == "espanol"]), max(transitions[language == "ingles"]))) |>
  filter(transitions == t_common) |> ungroup() |>
  select(grade = curso, category, language, transitions, nodes_mean) |>
  pivot_wider(names_from = language, values_from = nodes_mean) |>
  transmute(grade, category, transitions, es_nodes = espanol, en_nodes = ingles, ratio = es_nodes / en_nodes)
write_csv(at_equal, file.path(out_dir, paste0("net_accumulation_at_equal_transitions", tag, ".csv")))

message("04_networks.R done (window = ", window, ")")
