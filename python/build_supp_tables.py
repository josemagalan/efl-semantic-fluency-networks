# =============================================================================
# build_supp_tables.py — Supplementary Tables S1–S19
# Assembles Supplementary Tables S1–S19 from outputs/*.csv into
# outputs/supp_tables/tables.json, which build_supplementary.js reads.
# Run from anywhere:  python python/build_supp_tables.py
# Needs: pandas, numpy, scipy
# =============================================================================
import os, json
from pathlib import Path
import numpy as np, pandas as pd
from scipy.stats import wilcoxon
R = str(Path(__file__).resolve().parent.parent)   # repository root

# ---- Tables S1–S12 ----
import json, numpy as np
O = f"{R}/outputs"; ST = f"{R}/outputs/supp_tables"; os.makedirs(ST, exist_ok=True)
LANG = {"espanol": "Spanish", "ingles": "English"}; CAT = {"animales": "Animals", "frutas": "Fruits & vegetables", "cuerpo": "Body parts", "ropa": "Clothing"}
def p(x): return "< .001" if x < .001 else f"{x:.3f}".lstrip("0") if x < 1 else "1.000"
def f(x, d=2): return "—" if pd.isna(x) else f"{x:.{d}f}"
T = {}
# S1 sources
s = pd.read_csv(f"{O}/norms_sources.csv")
T["S1"] = {"title": "Lexical norms: sources, scales and assignment to responses.", "cols": ["Property", "Coding", "Source", "Reference population", "Scale", "Spanish responses", "English responses"],
           "rows": s.astype(str).values.tolist()}
# S2 coverage
c = pd.read_csv(f"{O}/norms_coverage.csv")
T["S2"] = {"title": "Proportion of analysed response tokens (after cleaning; Table S3) with a value for each norm, by language and category.", "cols": ["Language", "Category", "Tokens", "Mapped to concept", "AoA", "Frequency", "Familiarity / typicality", "AoA S1", "AoA S2"],
           "rows": [[LANG[r.language], CAT.get(r.category, "All"), str(r.n_tokens), f(r.mapped_to_concept), f(r.aoa_alonso), f(r.freq_subtlex), f(r.fam_moreno), f(r.aoa_moreno_S1), f(r.aoa_native_S2)] for r in c.itertuples()]}
# S3 cleaning
cl_ = pd.read_csv(f"{O}/responses_clean.csv")
veg = cl_[cl_.category=="frutas"].groupby("language").flag.apply(lambda s: (s=="vegetable_in_fruits").mean())
cs = pd.read_csv(f"{O}/cleaning_summary.csv").set_index("item").value
T["S3"] = {"title": "Corpus preparation.", "cols": ["Item", "Value"], "rows": [
    ["Written responses transcribed", f"{int(cs['tokens_original']):,}"], ["Within-task repetitions removed", str(int(cs['repetition_tokens_removed']))],
    ["Responses excluded as non-members or non-words (English)", str(int(cs['intrusion_flags_dropped']))],
    ["Valid responses analysed", f"{int(cs['tokens_clean']):,}"], ["Task sequences (child × language × category)", str(int(cs['tasks']))],
    ["Vegetables among fruits-and-vegetables responses, Spanish", f"{veg['espanol']:.0%}"], ["Vegetables among fruits-and-vegetables responses, English", f"{veg['ingles']:.0%}"]]}
# S4 productivity params
pp = pd.read_csv(f"{O}/models_productivity_parameters_full.csv")
lab = lambda s: s.replace("languageingles", "Language [English]").replace("curso", "Grade ").replace("categoryfrutas", "Category [fruits & veg.]").replace("categorycuerpo", "Category [body parts]").replace("categoryropa", "Category [clothing]").replace("sexnino", "Sex [boy]").replace(":", " × ").replace("serial_position_10", "Serial position (/10)").replace("serial_position", "Serial position")
T["S4"] = {"title": "Mixed-effects model of the number of valid responses per task, with the language × grade × category interaction (Gaussian, REML; random intercept for child). Reference levels: Spanish, Grade 4, animals, girl.",
           "cols": ["Term", "Estimate", "SE", "95% CI", "p"],
           "rows": [[lab(r.Parameter) if r.Effects=="fixed" else ("SD child intercept" if "Intercept" in r.Parameter else "SD residual"), f(r.Coefficient), f(r.SE), f"[{f(r.CI_low)}, {f(r.CI_high)}]" if r.Effects=="fixed" else "", p(r.p) if r.Effects=="fixed" else ""] for r in pp.itertuples()]}
# S5 contrasts + LRT
pc = pd.read_csv(f"{O}/models_productivity_contrasts.csv"); lrt = pd.read_csv(f"{O}/models_productivity_threeway_LRT.csv").iloc[1]
BY = {"curso": "Grade", "category": "Category", "cell": "Grade × category"}
lev = lambda r: str(int(r.curso)) if r.by == "curso" else (CAT[r.category] if r.by == "category" else f"{int(r.curso)}, {CAT[r.category]}")
T["S5"] = {"title": f"Spanish − English difference in valid responses (estimated marginal means from the model in Table S4), by grade and by category (averaged over the other factor) and in each grade × category cell. Compared with a model with all two-way interactions, the language × grade × category interaction improved fit, χ²({int(lrt.Df)}) = {lrt.Chisq:.1f}, p {p(lrt['Pr(>Chisq)'])}.",
           "cols": ["By", "Level", "Difference", "SE", "95% CI", "z", "p"],
           "rows": [[BY[r.by], lev(r), f(r.estimate), f(r.SE), f"[{f(r['asymp.LCL'])}, {f(r['asymp.UCL'])}]", f(r['z.ratio']), p(r['p.value'])] for _, r in pc.iterrows()]}
iv = pd.read_csv(f"{O}/models_individual_variation.csv")
T["S6"] = {"title": "Individual variation: children who completed tasks in both languages (mean Spanish minus mean English valid responses per child).",
           "cols": ["Grade", "Children", "Mean difference", "SD", "Range", "Spanish > English", "SD Spanish", "SD English"],
           "rows": [[str(r.curso), str(r.n_children), f(r.mean_diff), f(r.sd_diff), f"{r.min_diff:.1f} to {r.max_diff:.1f}", f"{r.pct_es_greater:.0%}", f(r.sd_es), f(r.sd_en)] for r in iv.itertuples()]}
# S7 serial slopes
ss = pd.read_csv(f"{O}/models_serial_slope_contrasts.csv")
sp_ = pd.read_csv(f"{O}/models_serial_slope_contrasts_pooled.csv").assign(curso="All")
ss = pd.concat([ss.assign(curso=ss.curso.astype(int).astype(str)), sp_], ignore_index=True)
ss["_o"] = ss.groupby("outcome", sort=False).ngroup()
ss = ss.sort_values(["_o", "curso"], key=lambda c: c if c.name == "_o" else c.map({"4": 0, "5": 1, "6": 2, "All": 3}), kind="stable")
ROLE = {"primary": "Primary", "S1": "Sensitivity S1", "S2": "Sensitivity S2", "submitted": "As submitted (mixed scales)"}
T["S7"] = {"title": "Spanish − English difference in the serial-position slope of age of acquisition (per 10 positions), by grade, for the primary coding, the two sensitivity codings and the coding used in the original submission. ‘All’: difference averaged over grades; the language × grade × position terms were not significant (Table S8). Models as in Table S8; positive values = steeper increase in Spanish.",
           "cols": ["Outcome", "Coding", "Grade", "Difference", "SE", "z", "p"],
           "rows": [[r.label, ROLE[r.role], str(r.curso), f(r.estimate, 3), f(r.SE, 3), f(r['z.ratio']), p(r['p.value'])] for _, r in ss[ss.outcome.str.startswith("aoa")].iterrows()]}
sp = pd.read_csv(f"{O}/models_serial_parameters_full.csv"); sp = sp[sp.outcome=="aoa_alonso"]
T["S8"] = {"title": "Mixed-effects model of age of acquisition (Alonso et al., 2015, years; concept level) by serial position (responses 1–30). A random slope for serial position was tried and dropped because the fit was singular.",
           "cols": ["Term", "Estimate", "SE", "95% CI", "p"],
           "rows": [[lab(r.Parameter) if r.Effects=="fixed" else ("SD child intercept" if "Intercept" in r.Parameter else "SD residual"), f(r.Coefficient, 3), f(r.SE, 3) if r.Effects=="fixed" else "", f"[{f(float(r.CI_low),3)}, {f(float(r.CI_high),3)}]" if r.Effects=="fixed" else "", p(float(r.p)) if r.Effects=="fixed" else ""] for r in sp.itertuples()]}
lx = pd.read_csv(f"{O}/models_lexical_language_contrasts_specs.csv")
LBL = {"aoa_alonso": "AoA (Alonso, years)", "freq_subtlex": "Frequency (SUBTLEX-ESP, log)", "fam_moreno": "Familiarity (Moreno)", "typ_moreno": "Typicality (Moreno)", "aoa_moreno": "AoA S1 (Moreno, 1–7)", "aoa_native_z": "AoA S2 (native norms, z)", "aoa_submitted": "AoA as submitted"}
T["S9"] = {"title": "Spanish − English differences in lexical properties of the words produced. A: response tokens, random intercept for child; B: one value per word type × grade × category (linear model). Both include language × grade and language × category.",
           "cols": ["Property", "Specification", "Difference", "SE", "p"],
           "rows": [[LBL[r.outcome], r.spec[0], f(r.estimate, 3), f(r.SE, 3), p(r['p.value'])] for _, r in lx[lx.outcome != "aoa_submitted"].sort_values(["outcome","spec"]).iterrows()]}
# S10 robustness
rb = pd.read_csv(f"{O}/robust_language_contrasts.csv")
ML = {"n_nodes": "Nodes", "n_edges": "Edges", "density": "Density", "clustering_average_local": "Local clustering", "modularity_louvain": "Modularity (Louvain)"}
ob_ = pd.read_csv(f"{O}/net_observed_metrics.csv")
rows = []
for m in ML:
    o_es = ob_[ob_.language=="espanol"][m if m!="modularity_louvain" else "q_weighted_mean50"].mean(); o_en = ob_[ob_.language=="ingles"][m if m!="modularity_louvain" else "q_weighted_mean50"].mean()
    rows.append([ML[m], "Observed", f(o_es, 3), f(o_en, 3), "", ""])
    for pr, plab in [("transition_matched", "Transition-matched"), ("participant_matched", "Child-matched")]:
        r = rb[(rb.procedure==pr)&(rb.metric==m)].iloc[0]
        rows.append([ML[m], plab, f(r.espanol_mean, 3), f(r.ingles_mean, 3), f"{r.diff_mean:.3f} [{r.diff_lo:.3f}, {r.diff_hi:.3f}]", f"{r.mean_cells_es_greater_of_12:.1f}"])
T["S10"] = {"title": "Network metrics observed and after equating data volume (1,000 resamples per grade × category). Means over the 12 grade × category networks; interval = 2.5th–97.5th percentile of the mean difference across resamples. For the resampled conditions, cells Spanish > English is the mean number of cells (out of 12) across the 1,000 resamples.",
           "cols": ["Metric", "Condition", "Spanish", "English", "Difference [range]", "Cells Spanish > English (of 12)"], "rows": rows}
# S11 identical nodes & S12 null
sh_ = pd.read_csv(f"{O}/net_shared_concepts_metrics.csv"); nm_ = pd.read_csv(f"{O}/net_null_models.csv")
def pair_rows(df, metrics, names, d=3):
    out = []
    for m, nm in zip(metrics, names):
        a = df[df.language=="espanol"].sort_values(["curso","category"])[m].values; b = df[df.language=="ingles"].sort_values(["curso","category"])[m].values
        pv = wilcoxon(a, b).pvalue if np.any(a!=b) else 1.0
        out.append([nm, f(a.mean(), d), f(b.mean(), d), str(int((a>b).sum())), p(pv)])
    return out
T["S11"] = {"title": "Networks restricted to an identical node set: the Spanish concepts produced in both languages in each grade × category (English words mapped to their Spanish concept). Paired Wilcoxon signed-rank tests over the 12 grade × category cells.",
            "cols": ["Metric", "Spanish", "English", "Cells Spanish > English", "p"],
            "rows": [["Nodes (identical)", f(sh_[sh_.language=='espanol'].n_nodes.mean(),1), f(sh_[sh_.language=='ingles'].n_nodes.mean(),1), "—", "—"]] +
                    pair_rows(sh_, ["n_edges","density","clustering_average_local","aspl_giant","q_weighted_mean50"], ["Edges","Density","Local clustering","Average shortest path","Modularity (Louvain, mean of 50 runs)"])}
T["S12"] = {"title": "Metrics relative to null models (1,000 degree-preserving rewirings and 1,000 Erdős–Rényi graphs with the same numbers of nodes and edges per network). Paired Wilcoxon tests over the 12 cells.",
            "cols": ["Metric", "Spanish", "English", "Cells Spanish > English", "p"],
            "rows": pair_rows(nm_, ["C_ratio_er","L_ratio_er","small_world_sigma","Q_unweighted_obs","Q_rewired_mean","Q_excess","Q_z"],
                              ["Clustering / random clustering","Path length / random path length","Small-world index σ","Modularity (unweighted)","Modularity of degree-preserving null","Modularity above null","Modularity above null (z)"])}
acc_ = pd.read_csv(f"{O}/net_accumulation_at_equal_transitions.csv")

# ---- Tables S13–S19 and JSON ----
nmm = pd.read_csv(f"{O}/net_node_matched_summary.csv").merge(acc_.rename(columns={"grade":"curso","es_nodes":"acc_es","en_nodes":"acc_en","transitions":"acc_tr"}), on=["curso","category"])
T["S13"] = {"title": "Children and transitions that the Spanish data need to reach the size (nodes) of the English network, adding whole sequences in random order (1,000 iterations), and distinct words at equal numbers of transitions (accumulation curves, 200 orders). English children = children with at least one transition (two or more valid responses).",
            "cols": ["Grade", "Category", "English nodes", "English children", "Spanish children needed", "% of English children", "Spanish transitions needed", "% of English transitions", "Distinct words at equal transitions (Spanish / English)"],
            "rows": [[str(r.curso), CAT[r.category], str(r.en_nodes), str(r.en_children), f(r.children_used_mean,1), f"{r.children_used_mean/r.en_children:.0%}", f(r.transitions_used_mean,0), f"{r.transitions_used_mean/r.en_transitions:.0%}", f"{r.acc_es:.0f} / {r.acc_en:.0f} (at {r.acc_tr:.0f})"] for r in nmm.itertuples()]}
# S14 window-2 sensitivity
sh2 = pd.read_csv(f"{O}/net_shared_concepts_metrics_window2.csv"); nm2 = pd.read_csv(f"{O}/net_null_models_window2.csv")
T["S14"] = {"title": "Sensitivity analysis with window-based networks (responses up to two positions apart linked; cf. Goñi et al., 2011). Identical node sets and null-model ratios as in Tables S11–S12.",
            "cols": ["Metric", "Spanish", "English", "Cells Spanish > English", "p"],
            "rows": pair_rows(sh2, ["density","clustering_average_local","aspl_giant","q_weighted_mean50"], ["Density (identical nodes)","Local clustering (identical nodes)","Average shortest path (identical nodes)","Modularity (identical nodes)"]) +
                    pair_rows(nm2, ["C_ratio_er","small_world_sigma","Q_excess"], ["Clustering / random clustering","Small-world index σ","Modularity above null"])}
# S15 overlap summary
ovs = pd.read_csv(f"{O}/overlap_summary.csv")
T["S15"] = {"title": "Spanish concepts in each Spanish network that were also produced in English by children of the same grade (each English word mapped to one Spanish concept through translation pairs and the authors' dictionary; see S1).",
            "cols": ["Grade", "Category", "Spanish concepts", "Also produced in English", "Proportion", "Mean L1 strength, shared", "Mean L1 strength, not shared"],
            "rows": [[str(r.curso), CAT[r.category], str(r.n_spanish_concepts), str(r.n_in_L2), f(r.prop_in_L2), f(r.mean_strength_shared,1), f(r.mean_strength_not_shared,1)] for r in ovs.itertuples()]}
oc1 = pd.read_csv(f"{O}/overlap_centrality_models.csv").assign(net="Adjacent"); oc2 = pd.read_csv(f"{O}/overlap_centrality_models_window2.csv").assign(net="Window 2")
oc = pd.concat([oc1, oc2]); oc = oc[oc.centrality.isin(["strength_z","degree_z","eigenvector_z","pagerank_z"]) & (oc.outcome == "count")]
oc = oc[(oc.net == "Adjacent") | oc.centrality.isin(["eigenvector_z","pagerank_z"])]
CEN = {"strength_z": "Strength", "degree_z": "Degree", "eigenvector_z": "Eigenvector", "pagerank_z": "PageRank"}
oc = oc.assign(ctrl=oc.lexical_controls.astype(int))
# sensitivity: + L1 lexical availability index (06_overlap.R)
av1 = pd.read_csv(f"{O}/overlap_centrality_models_availability.csv").assign(net="Adjacent"); av2 = pd.read_csv(f"{O}/overlap_centrality_models_availability_window2.csv").assign(net="Window 2")
av = pd.concat([av1, av2]); av = av[av.centrality.isin(["eigenvector_z","pagerank_z"]) & (av.outcome == "count") & (av.controls == "producers_z + availability_z")].assign(ctrl=2)
r_av = av1[(av1.centrality == "eigenvector_z") & (av1.outcome == "count") & (av1.controls == "producers_z + availability_z")].r_centrality_availability.iloc[0]
oc = pd.concat([oc, av], ignore_index=True)
oc = oc.assign(o=oc.centrality.map(list(CEN).index)).sort_values(["o","net","ctrl"])
CTRL = {0: "producers, grade, category", 1: "+ lexical", 2: "+ L1 availability"}
T["S16"] = {"title": f"L1 centrality as a predictor of L2 production of the same concept. Unit: Spanish concept × grade × category. Quasi-binomial model of the proportion of children of the same grade who produced the concept in English. All models control for the number of Spanish producers (z), grade and category; ‘+ lexical’ adds the concept's AoA, frequency and typicality; ‘+ L1 availability’ adds the concept's lexical availability index in Spanish (producers weighted by the position at which they produced it; López Chávez and Strassburger's formula, see Callealta & Gallego, 2016), which correlates r = {r_av:.2f} with eigenvector centrality, so the two cannot be separated in these data. OR per SD of centrality within network.",
            "cols": ["L1 centrality", "Network", "Controls", "n", "OR", "95% CI", "p"],
            "rows": [[CEN[r.centrality], r.net, CTRL[r.ctrl], str(int(r.n)), f(r.OR), f"[{f(r.CI_low)}, {f(r.CI_high)}]", p(r.p)] for r in oc.itertuples()]}
# S17 communities & roles
ob = pd.read_csv(f"{O}/comm_observed_summary.csv"); sh = pd.read_csv(f"{O}/comm_shared_concepts_summary.csv"); nm = pd.read_csv(f"{O}/comm_spanish_node_matched_summary.csv")
rows = []
for v, nmv, d in [("n_nodes","Nodes",1),("n_communities","Communities",2),("largest_prop","Largest community (share of nodes)",3),("prop_hubs","Hubs (share of nodes)",3),("prop_connectors","Connectors (share of nodes)",3),("mean_P","Mean participation coefficient",3),("q_best","Modularity (best of 100 Louvain runs)",3)]:
    for cond, es, en in [("Observed", ob[ob.language=="espanol"], ob[ob.language=="ingles"]), ("Identical node sets", sh[sh.language=="espanol"], sh[sh.language=="ingles"])]:
        a = es.sort_values(["curso","category"])[v].values; b = en.sort_values(["curso","category"])[v].values
        pv = wilcoxon(a, b).pvalue if np.any(a!=b) else 1.0
        rows.append([nmv, cond, f(a.mean(), d), f(b.mean(), d), str(int((a>b).sum())), p(pv) if v!="n_nodes" else "—"])
T["S17"] = {"title": "Louvain communities and Guimerà–Amaral word roles (hub: within-community strength z ≥ 2.5; connector: participation coefficient P > 0.62), with and without control for network size. Means over the 12 grade × category networks; paired Wilcoxon tests over cells.",
            "cols": ["Measure", "Comparison", "Spanish", "English", "Cells Spanish > English", "p"], "rows": rows}
ev = pd.read_csv(f"{O}/comm_evolution_across_grades.csv")
T["S18"] = {"title": "Continuity of community structure across consecutive grades, within language and category. NMI between the two partitions over the words present in both grades; best-match Jaccard: mean overlap of each community with its most similar community in the next grade; same quadrant: share of communities whose best match lies in the same thematic quadrant.",
            "cols": ["Language", "Category", "Grades", "Common words", "NMI", "Best-match Jaccard", "Same quadrant"],
            "rows": [[LANG[r.language], CAT[r.category], f"{int(r['from'])}→{int(r['to'])}", str(int(r.common_words)), f(r.nmi), f(r.mean_best_jaccard), f"{r.prop_same_quadrant:.0%}"] for _, r in ev.iterrows()]}
cr = pd.read_csv(f"{O}/comm_crosslanguage_correspondence.csv")
g = cr.groupby(["curso","category"]).agg(n=("en_community","size"), j=("jaccard","mean"), cov=("prop_en_in_best_es","mean"),
       hi=("correspondence", lambda s: (s=="high").mean()), med=("correspondence", lambda s: (s=="medium").mean()),
       same=("en_quadrant", lambda s: (s.values==cr.loc[s.index,"es_quadrant"].values).mean())).reset_index()
T["S19"] = {"title": "Correspondence between English and Spanish communities (same grade and category). For each English community, its concepts were compared with each Spanish community; best match by Jaccard index. Correspondence: high ≥ .50, medium .25–.49, low < .25.",
            "cols": ["Grade", "Category", "English communities", "Mean Jaccard", "English concepts in best Spanish community", "High / medium", "Same thematic quadrant"],
            "rows": [[str(r.curso), CAT[r.category], str(r.n), f(r.j), f"{r.cov:.0%}", f"{r.hi:.0%} / {r.med:.0%}", f"{r.same:.0%}"] for r in g.itertuples()]}
# Final formatting: cell counts as integers (S10), edges to one decimal (S11)
for row in T["S10"]["rows"]:
    if row[5] not in ("", "—") and float(row[5]).is_integer():
        row[5] = str(int(float(row[5])))
for row in T["S11"]["rows"]:
    if row[0] == "Edges":
        row[1], row[2] = f"{float(row[1]):.1f}", f"{float(row[2]):.1f}"
json.dump(T, open(f"{ST}/tables.json","w"), ensure_ascii=False, indent=1)
for k in T: print(k, len(T[k]["rows"]))
