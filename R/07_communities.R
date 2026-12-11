# =============================================================================
# 07_communities.R  —  Louvain communities, Guimerà–Amaral roles and thematic
#                      map, with network-size control
# -----------------------------------------------------------------------------
# The submitted Supplementary (S2–S7) computed communities, word roles and
# thematic maps on networks whose node counts differ by a factor of ~2 between
# languages; number of communities, largest-community share and hub counts all
# depend on network size. This script recomputes them on the cleaned corpus:
#   (A) observed networks, with Louvain run 100 times (partition of highest
#       modularity kept; stability = mean NMI between runs and that partition);
#   (B) identical node sets: both languages restricted to the Spanish concepts
#       produced in both languages (as in 04_networks.R, section 3);
#   (C) Spanish networks subsampled (whole children's sequences) to the English
#       node count, B_NODE iterations (as in 04_networks.R, section 4).
# Roles follow the original code (Guimerà & Amaral 2005): within-community
# strength z and participation coefficient P; hub = z >= 2.5.
# Thematic map: Callon centrality (weight of a community's external edges) and
# density (internal weight per word x 100), as in the original; for a size-
# robust display both are converted to within-network percentile ranks.
# Inputs : outputs/responses_clean.csv, norms_token_level.csv
# Outputs: outputs/comm_*.csv
# =============================================================================

source(file.path(Sys.getenv("SEM2L_REV", "R"), "00_functions.R"))
suppressMessages(library(igraph))
out_dir <- Sys.getenv("SEM2L_OUT", "outputs")
B_LOUV  <- as.integer(Sys.getenv("SEM2L_B_LOUVAIN", "100"))
B_NODE  <- as.integer(Sys.getenv("SEM2L_B_NODE_COMM", "200"))
set.seed(20261213)

clean <- load_clean(out_dir)
trans <- build_transitions(clean, 1)
edges <- condition_edges(trans)
conds <- edges |> distinct(language, curso, category)

classify_role <- function(z, p) {
  case_when(z < 2.5 & p <= 0.05 ~ "R1 ultraperipheral", z < 2.5 & p <= 0.62 ~ "R2 peripheral",
            z < 2.5 & p <= 0.80 ~ "R3 non-hub connector", z < 2.5 ~ "R4 non-hub kinless",
            p <= 0.30 ~ "R5 provincial hub", p <= 0.75 ~ "R6 connector hub", TRUE ~ "R7 kinless hub")
}

best_louvain <- function(g, reps = B_LOUV) {
  parts <- replicate(reps, membership(cluster_louvain(g, weights = E(g)$weight)), simplify = FALSE)
  q <- map_dbl(parts, \(m) modularity(g, m, weights = E(g)$weight))
  best <- parts[[which.max(q)]]
  list(membership = as.integer(best), q_best = max(q), q_mean = mean(q),
       nmi_mean = mean(map_dbl(parts, \(m) compare(m, best, method = "nmi"))))
}

community_profile <- function(g, memb) {
  el <- as_data_frame(g, "edges")
  m <- setNames(memb, V(g)$name)
  el$cf <- m[el$from]; el$ct <- m[el$to]
  inc <- bind_rows(el |> transmute(node = from, c_self = cf, c_other = ct, weight),
                   el |> transmute(node = to,   c_self = ct, c_other = cf, weight))
  P <- inc |> group_by(node, c_other) |> summarise(s = sum(weight), .groups = "drop") |>
    group_by(node) |> summarise(P = 1 - sum((s / sum(s))^2), .groups = "drop")
  W <- inc |> filter(c_self == c_other) |> group_by(node) |> summarise(w = sum(weight), .groups = "drop")
  roles <- tibble(node = names(m), community = unname(m)) |>
    left_join(P, by = "node") |> left_join(W, by = "node") |>
    mutate(P = replace_na(P, 0), w = replace_na(w, 0)) |>
    group_by(community) |>
    mutate(z = if (n() > 1 && sd(w) > 0) (w - mean(w)) / sd(w) else 0) |> ungroup() |>
    mutate(role = classify_role(z, P))
  sizes <- table(m)
  ext <- el |> filter(cf != ct) |> select(weight, cf, ct) |>
    pivot_longer(c(cf, ct), values_to = "community") |> group_by(community) |>
    summarise(callon_centrality = sum(weight), .groups = "drop")
  int <- el |> filter(cf == ct) |> group_by(community = cf) |>
    summarise(internal_weight = sum(weight), .groups = "drop")
  comms <- tibble(community = as.integer(names(sizes)), n_words = as.integer(sizes)) |>
    left_join(ext, by = "community") |> left_join(int, by = "community") |>
    mutate(across(c(callon_centrality, internal_weight), \(x) replace_na(x, 0)),
           callon_density = internal_weight / n_words * 100)
  list(roles = roles, comms = comms,
       summary = tibble(n_nodes = vcount(g), n_communities = sum(sizes >= 2),   # isolated nodes are not communities
                        n_communities_3plus = sum(sizes >= 3),
                        largest_prop = max(sizes) / vcount(g),
                        hubs = sum(roles$z >= 2.5), prop_hubs = mean(roles$z >= 2.5),
                        connectors = sum(roles$role %in% c("R3 non-hub connector", "R4 non-hub kinless", "R6 connector hub", "R7 kinless hub")),
                        prop_connectors = mean(roles$role %in% c("R3 non-hub connector", "R4 non-hub kinless", "R6 connector hub", "R7 kinless hub")),
                        mean_P = mean(roles$P)))
}

# ---- (A) observed networks ----------------------------------------------------------------
obs <- conds |> pmap(\(language, curso, category) {
  g <- graph_from_edges(edges |> filter(language == !!language, curso == !!curso, category == !!category))
  bl <- best_louvain(g)
  pr <- community_profile(g, bl$membership)
  key <- tibble(language = language, curso = curso, category = category)
  list(summary = bind_cols(key, pr$summary, tibble(q_best = bl$q_best, q_mean = bl$q_mean, louvain_nmi_stability = bl$nmi_mean)),
       roles = bind_cols(key[rep(1, nrow(pr$roles)), ], pr$roles),
       comms = bind_cols(key[rep(1, nrow(pr$comms)), ], pr$comms))
})
obs_summary <- map_dfr(obs, "summary")
obs_roles   <- map_dfr(obs, "roles")
thematic <- map_dfr(obs, "comms") |>
  group_by(language, curso, category) |>
  mutate(centrality_pct = (rank(callon_centrality, ties.method = "average") - 0.5) / n(),
         density_pct    = (rank(callon_density,    ties.method = "average") - 0.5) / n(),
         quadrant = case_when(centrality_pct >= 0.5 & density_pct >= 0.5 ~ "motor",
                              centrality_pct >= 0.5 ~ "basic/transversal",
                              density_pct >= 0.5 ~ "niche/specialised",
                              TRUE ~ "peripheral/emerging")) |>
  ungroup()
# label each community by its most-produced word
top_word <- clean |> count(language, curso = as.character(curso), category, word_clean, name = "n")
thematic <- thematic |>
  left_join(obs_roles |> select(language, curso, category, node, community), by = c("language", "curso", "category", "community"),
            relationship = "many-to-many") |>
  left_join(top_word, by = c("language", "curso", "category", "node" = "word_clean")) |>
  group_by(language, curso, category, community) |>
  arrange(desc(n), .by_group = TRUE) |>
  summarise(across(c(n_words, callon_centrality, internal_weight, callon_density, centrality_pct, density_pct, quadrant), first),
            top_words = paste(head(node, 3), collapse = ", "), .groups = "drop")

# ---- (A2) evolution across grades and correspondence across languages -------------------------
memb_tbl <- obs_roles |> select(language, curso, category, node, community)
nmi_common <- function(a, b) {        # partitions of two networks compared on their common words
  j <- inner_join(a, b, by = "node")
  if (nrow(j) < 3) return(c(common = nrow(j), nmi = NA_real_))
  c(common = nrow(j), nmi = compare(j$community.x, j$community.y, method = "nmi"))
}
evolution <- expand_grid(language = c("espanol", "ingles"), category = unique(conds$category), from = c("4", "5")) |>
  mutate(to = as.character(as.integer(from) + 1)) |>
  pmap_dfr(\(language, category, from, to) {
    a <- memb_tbl |> filter(language == !!language, category == !!category, curso == from) |> select(node, community)
    b <- memb_tbl |> filter(language == !!language, category == !!category, curso == to) |> select(node, community)
    r <- nmi_common(a, b)
    # quadrant shift of the best-matching community (Jaccard on words)
    ta <- thematic |> filter(language == !!language, category == !!category, curso == from)
    tb <- thematic |> filter(language == !!language, category == !!category, curso == to)
    best <- a |> group_by(community) |> group_modify(\(x, k) {
      cand <- b |> group_by(community) |> summarise(j = length(intersect(x$node, node)) / length(union(x$node, node)), .groups = "drop") |>
        slice_max(j, n = 1, with_ties = FALSE)
      tibble(to_community = cand$community, jaccard = cand$j)
    }) |> ungroup() |>
      left_join(ta |> select(community, q_from = quadrant), by = "community") |>
      left_join(tb |> select(to_community = community, q_to = quadrant), by = "to_community")
    tibble(language = language, category = category, from = from, to = to,
           common_words = r[["common"]], nmi = r[["nmi"]],
           mean_best_jaccard = mean(best$jaccard), prop_same_quadrant = mean(best$q_from == best$q_to, na.rm = TRUE))
  })
write_csv(evolution, file.path(out_dir, "comm_evolution_across_grades.csv"))

concept_of <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE) |>
  distinct(language, category, word_clean, concept_es) |>
  mutate(concept = concept_es) |> distinct(language, category, word_clean, .keep_all = TRUE)   # one concept per word (01_norms.R)
memb_c <- memb_tbl |> left_join(concept_of |> select(language, category, node = word_clean, concept), by = c("language", "category", "node")) |>
  filter(!is.na(concept))
correspondence <- memb_c |> filter(language == "ingles") |> distinct(curso, category, community) |>
  pmap_dfr(\(curso, category, community) {
    en <- memb_c |> filter(language == "ingles", curso == !!curso, category == !!category, community == !!community) |> pull(concept) |> unique()
    es <- memb_c |> filter(language == "espanol", curso == !!curso, category == !!category)
    cand <- es |> group_by(community) |> summarise(j = length(intersect(en, concept)) / length(union(en, concept)),
                                                   covered = length(intersect(en, concept)) / length(en), .groups = "drop") |>
      slice_max(j, n = 1, with_ties = FALSE)
    tibble(curso = curso, category = category, en_community = community, en_size = length(en),
           es_community = cand$community, jaccard = cand$j, prop_en_in_best_es = cand$covered)
  }) |>
  left_join(thematic |> filter(language == "ingles") |> select(curso, category, en_community = community, en_quadrant = quadrant, en_top = top_words),
            by = c("curso", "category", "en_community")) |>
  left_join(thematic |> filter(language == "espanol") |> select(curso, category, es_community = community, es_quadrant = quadrant, es_top = top_words),
            by = c("curso", "category", "es_community")) |>
  mutate(correspondence = case_when(jaccard >= 0.5 ~ "high", jaccard >= 0.25 ~ "medium", jaccard > 0 ~ "low", TRUE ~ "none"))
write_csv(correspondence, file.path(out_dir, "comm_crosslanguage_correspondence.csv"))

write_csv(obs_summary, file.path(out_dir, "comm_observed_summary.csv"))
write_csv(obs_roles,   file.path(out_dir, "comm_observed_roles.csv"))
write_csv(thematic,    file.path(out_dir, "comm_thematic_map.csv"))

# ---- (B) identical node sets ----------------------------------------------------------------
cmap <- read_csv(file.path(out_dir, "norms_token_level.csv"), show_col_types = FALSE) |>
  distinct(language, category, word_clean, concept_es) |>
  mutate(concept = concept_es) |> filter(!is.na(concept)) |>   # one concept per word (01_norms.R)
  distinct(language, category, word_clean, .keep_all = TRUE)
cedges <- edges |>
  left_join(cmap |> select(language, category, from = word_clean, cf = concept), by = c("language", "category", "from")) |>
  left_join(cmap |> select(language, category, to = word_clean, ct = concept), by = c("language", "category", "to")) |>
  filter(!is.na(cf), !is.na(ct), cf != ct) |>
  transmute(language, curso, category, from = pmin(cf, ct), to = pmax(cf, ct), weight) |>
  group_by(language, curso, category, from, to) |> summarise(weight = sum(weight), .groups = "drop")
shared <- cedges |> pivot_longer(c(from, to), values_to = "concept") |>
  distinct(language, curso, category, concept) |>
  group_by(curso, category, concept) |> filter(n_distinct(language) == 2) |> ungroup() |>
  distinct(curso, category, concept)
shared_summary <- conds |> pmap_dfr(\(language, curso, category) {
  s <- shared |> filter(curso == !!curso, category == !!category) |> pull(concept)
  e <- cedges |> filter(language == !!language, curso == !!curso, category == !!category, from %in% s, to %in% s)
  g <- graph_from_data_frame(e |> select(from, to, weight), directed = FALSE, vertices = tibble(name = s))
  # same vertex set as 04_networks.R (shared concepts with no edge among them stay, as isolates)
  bl <- best_louvain(g)
  bind_cols(tibble(language = language, curso = curso, category = category),
            community_profile(g, bl$membership)$summary, tibble(q_best = bl$q_best))
})
write_csv(shared_summary, file.path(out_dir, "comm_shared_concepts_summary.csv"))

# ---- (C) Spanish subsampled to the English node count -------------------------------------------
nm <- conds |> filter(language == "ingles") |> select(curso, category) |> pmap_dfr(\(curso, category) {
  en_n <- obs_summary |> filter(language == "ingles", curso == !!curso, category == !!category) |> pull(n_nodes)
  es_tr <- trans |> filter(language == "espanol", curso == !!curso, category == !!category)
  words_by_id <- split(c(es_tr$from, es_tr$to), c(es_tr$participant_stable_id, es_tr$participant_stable_id))
  ids <- names(words_by_id)
  map_dfr(seq_len(B_NODE), \(b) {
    ord <- sample(ids); seen <- character(0); k <- 0
    while (length(seen) < en_n && k < length(ord)) { k <- k + 1; seen <- union(seen, words_by_id[[ord[k]]]) }
    g <- graph_from_edges(condition_edges(es_tr |> filter(participant_stable_id %in% ord[seq_len(k)])))
    bl <- best_louvain(g, reps = 10)
    community_profile(g, bl$membership)$summary |> mutate(iteration = b, q_best = bl$q_best)
  }) |> mutate(curso = curso, category = category)
})
nm_summary <- nm |> group_by(curso, category) |>
  summarise(across(c(n_nodes, n_communities, n_communities_3plus, largest_prop, hubs, prop_hubs,
                     connectors, prop_connectors, mean_P, q_best), mean), .groups = "drop") |>
  mutate(language = "espanol (node-matched)")
write_csv(nm_summary, file.path(out_dir, "comm_spanish_node_matched_summary.csv"))
message("07_communities.R done")
