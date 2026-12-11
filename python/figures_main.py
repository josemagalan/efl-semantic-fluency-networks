"""figures_main.py — main-text Figures 1, 2, 4 and 5 of the manuscript

Figure 3 (networks, Grade 5 animals) is drawn by figures_code.py.
Run after run_all.R:
    python python/figures_main.py
Needs: pandas, numpy, matplotlib.
Writes: figures/main_fig1_productivity.png, main_fig2_serial_aoa.png,
        main_fig4_size_control.png, main_fig5_overlap.png
"""
from pathlib import Path
import numpy as np, pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.ticker
from matplotlib.lines import Line2D

ROOT = Path(__file__).resolve().parent.parent   # repository root
OUT, FIG = ROOT / "outputs", ROOT / "figures"
FIG.mkdir(exist_ok=True)
plt.rcParams.update({"font.size": 9, "axes.titlesize": 9, "axes.labelsize": 9, "xtick.labelsize": 8,
                     "ytick.labelsize": 8, "legend.fontsize": 8, "legend.frameon": False,
                     "axes.spines.top": False, "axes.spines.right": False,
                     "xtick.direction": "out", "ytick.direction": "out",
                     "axes.titlelocation": "left", "axes.titleweight": "normal",
                     "savefig.dpi": 400, "savefig.bbox": "tight", "pdf.fonttype": 42})
ES_C, EN_C = "#D55E00", "#0072B2"
CATS = [("animales", "Animals"), ("frutas", "Fruits and vegetables"), ("cuerpo", "Body parts"), ("ropa", "Clothing")]
GR = [4, 5, 6]


def letter(ax, s):
    ax.text(-0.16, 1.06, s, transform=ax.transAxes, fontweight="bold", fontsize=10, va="bottom")


def lang_legend(fig, extra=()):
    h = [Line2D([], [], color=ES_C, marker="o", label="Spanish (L1)"),
         Line2D([], [], color=EN_C, marker="o", label="English (L2)"), *extra]
    fig.legend(handles=h, loc="lower center", ncol=len(h), bbox_to_anchor=(0.5, -0.02))


# ---- Figure 1: productivity --------------------------------------------------------------
# Methods: Figure 1
# 1. Cleaned corpus (within-task repetitions and non-member English responses removed).
# 2. Number of unique valid responses per child and task (models_task_productivity.csv).
# 3. Points are means per language x grade x category; error bars are standard errors across children.
tp = pd.read_csv(OUT / "models_task_productivity.csv")
fig, axes = plt.subplots(2, 2, figsize=(6.0, 4.6), sharex=True, sharey=True)
for ax, (cat, lab) in zip(axes.flat, CATS):
    for lang, c, dx in (("espanol", ES_C, -0.06), ("ingles", EN_C, 0.06)):
        d = tp[(tp.language == lang) & (tp.category == cat)].groupby("curso").n_valid
        m, se = d.mean(), d.sem()
        ax.errorbar(np.array(GR) + dx, m.loc[GR], yerr=se.loc[GR], color=c, marker="o", ms=4, lw=1.3, capsize=2)
    ax.set_title(lab)
    ax.set_xticks(GR)
for ax in axes[1]: ax.set_xlabel("Grade")
for ax in axes[:, 0]: ax.set_ylabel("Valid responses per task")
fig.tight_layout(rect=(0, 0.05, 1, 1))
lang_legend(fig)
fig.savefig(FIG / "main_fig1_productivity.png"); plt.close(fig)

# ---- Figure 2: serial AoA slope contrasts ------------------------------------------------
# Methods: Figure 2
# 1. Response-level mixed model of concept AoA (Alonso et al., 2015, years) on language x grade x serial position (/10), category and sex, random intercept for child (responses 1-30).
# 2. Spanish - English difference in the AoA slope per grade and averaged over grades (emtrends, asymptotic df).
# 3. Error bars are 95% confidence intervals (estimate +/- 1.96 SE); filled points p < .05.
ss = pd.read_csv(OUT / "models_serial_slope_contrasts.csv")
sp = pd.read_csv(OUT / "models_serial_slope_contrasts_pooled.csv")
ss = ss[ss.outcome == "aoa_alonso"].sort_values("curso")
sp = sp[sp.outcome == "aoa_alonso"]
est = list(ss.estimate) + [float(sp.estimate.iloc[0])]
se = list(ss.SE) + [float(sp.SE.iloc[0])]
pv = list(ss["p.value"]) + [float(sp["p.value"].iloc[0])]
x = [0, 1, 2, 3.4]
fig, ax = plt.subplots(figsize=(4.6, 3.0))
ax.axhline(0, color="#888888", lw=0.8, ls="--")
for xi, e, s, p in zip(x, est, se, pv):
    ax.errorbar(xi, e, yerr=1.96 * s, color="#333333", capsize=3, lw=1.2, zorder=1)
    ax.plot(xi, e, "o", ms=7, mec="#333333", mfc="#009E73" if p < .05 else "white", zorder=2)
ax.set_xticks(x, ["Grade 4", "Grade 5", "Grade 6", "All grades"])
ax.axvline(2.7, color="#cccccc", lw=0.8)
ax.set_ylabel("Spanish − English difference\nin AoA slope (years per 10 positions)")
ax.legend(handles=[Line2D([], [], marker="o", ls="", mfc="#009E73", mec="#333333", label="p < .05"),
                   Line2D([], [], marker="o", ls="", mfc="white", mec="#333333", label="n.s.")],
          loc="upper right")
ax.margins(x=0.08)
fig.tight_layout()
fig.savefig(FIG / "main_fig2_serial_aoa.png"); plt.close(fig)

# ---- Figure 4: network size and structure with size control -------------------------------
# Methods: Figure 4
# 1. Adjacent-transition networks per language x grade x category (cleaned corpus); edges weighted by the number of children.
# 2. Panel a: number of nodes in the observed networks and in Spanish networks with the number of transitions matched to English (mean of 1,000 resamples).
# 3. Panels b-d: both networks restricted to an identical node set (concepts produced in both languages); density, mean local clustering and weighted Louvain modularity (mean of 50 runs).
# 4. Points are means over the four categories; error bars are standard errors across categories.
ob = pd.read_csv(OUT / "net_observed_metrics.csv")
rs = pd.read_csv(OUT / "robust_summary.csv")
sh = pd.read_csv(OUT / "net_shared_concepts_metrics.csv")


def by_grade(df, lang, col):
    g = df[df.language == lang].groupby("curso")[col]
    return g.mean().loc[GR], g.sem().loc[GR]


fig, axes = plt.subplots(2, 2, figsize=(6.0, 4.8), sharex=True)
ax = axes[0, 0]
for lang, c, dx, src, col, ls, lab in (("espanol", ES_C, -0.08, ob, "n_nodes", "-", None),
                                        ("ingles", EN_C, 0.0, ob, "n_nodes", "-", None),
                                        ("espanol", ES_C, 0.08, rs[rs.procedure == "transition_matched"], "n_nodes_mean", "--", None)):
    m, s = by_grade(src, lang, col)
    ax.errorbar(np.array(GR) + dx, m, yerr=s, color=c, ls=ls, marker="o" if ls == "-" else "s",
                mfc=c if ls == "-" else "white", ms=4, lw=1.3, capsize=2)
ax.set_title("Nodes (observed and transition-matched)"); ax.set_ylabel("Nodes")
letter(ax, "a")
for ax, col, ttl, lab, L in ((axes[0, 1], "density", "Density, identical nodes", "Density", "b"),
                             (axes[1, 0], "clustering_average_local", "Local clustering, identical nodes", "Clustering", "c"),
                             (axes[1, 1], "q_weighted_mean50", "Modularity, identical nodes", "Modularity", "d")):
    for lang, c, dx in (("espanol", ES_C, -0.05), ("ingles", EN_C, 0.05)):
        m, s = by_grade(sh, lang, col)
        ax.errorbar(np.array(GR) + dx, m, yerr=s, color=c, marker="o", ms=4, lw=1.3, capsize=2)
    ax.set_title(ttl); ax.set_ylabel(lab); letter(ax, L)
for ax in axes[1]: ax.set_xlabel("Grade"); ax.set_xticks(GR)
fig.tight_layout(rect=(0, 0.06, 1, 1))
lang_legend(fig, (Line2D([], [], color=ES_C, ls="--", marker="s", mfc="white",
                         label="Spanish, transitions matched to English"),))
fig.savefig(FIG / "main_fig4_size_control.png"); plt.close(fig)

# ---- Figure 5: overlap and L1 centrality --------------------------------------------------
# Methods: Figure 5
# 1. Panel a: proportion of the Spanish concepts in each Spanish network that children of the same grade also produced in English (English words mapped to one Spanish concept).
# 2. Panel b: quasi-binomial models of the proportion of children producing each Spanish concept in English, per SD of L1 centrality, controlling for the number of Spanish producers, grade and category; open points add the concept's AoA, frequency and typicality; triangles add the concept's L1 lexical availability index (eigenvector centrality and PageRank).
# 3. Error bars are 95% confidence intervals; log scale.
ov = pd.read_csv(OUT / "overlap_summary.csv")
oc = pd.read_csv(OUT / "overlap_centrality_models.csv")
CC = {"animales": "#D55E00", "frutas": "#009E73", "cuerpo": "#0072B2", "ropa": "#CC79A7"}
fig, (a1, a2) = plt.subplots(2, 1, figsize=(5.2, 6.0), gridspec_kw={"height_ratios": [1, 1]})
for cat, lab in CATS:
    d = ov[ov.category == cat].sort_values("curso")
    a1.plot(d.curso, d.prop_in_L2, marker="o", color=CC[cat], lw=1.3, ms=4)
    a1.text(6.08, d.prop_in_L2.iloc[-1], lab, color=CC[cat], va="center", fontsize=8)
a1.set_xticks(GR); a1.set_xlim(3.8, 7.0); a1.set_xlabel("Grade")
a1.set_ylabel("Spanish concepts also\nproduced in English")
a1.yaxis.set_major_locator(matplotlib.ticker.MultipleLocator(0.05))
a1.yaxis.set_major_formatter(matplotlib.ticker.PercentFormatter(1.0, decimals=0))
letter(a1, "a")
CEN = [("strength_z", "Strength"), ("degree_z", "Degree"), ("eigenvector_z", "Eigenvector centrality"), ("pagerank_z", "PageRank")]
av = pd.read_csv(OUT / "overlap_centrality_models_availability.csv")
av = av[(av.outcome == "count") & (av.controls == "producers_z + availability_z")]
for i, (cz, lab) in enumerate(CEN):
    rows = [(oc[(oc.centrality == cz) & (oc.outcome == "count") & (oc.lexical_controls == lex)].iloc[0], mfc, "o")
            for lex, mfc in ((False, "#333333"), (True, "white"))]
    if cz in ("eigenvector_z", "pagerank_z"):
        rows.append((av[av.centrality == cz].iloc[0], "#333333", "^"))
    offsets = (-0.18, 0.0, 0.18) if len(rows) == 3 else (-0.12, 0.12)
    for (r, mfc, mk), dy in zip(rows, offsets):
        a2.errorbar(r.OR, i + dy, xerr=[[r.OR - r.CI_low], [r.CI_high - r.OR]], fmt=mk, color="#333333",
                    mfc=mfc, ms=5, capsize=2, lw=1.1)
a2.axvline(1, color="#888888", ls="--", lw=0.8)
a2.set_xscale("log"); a2.set_xticks([0.1, 0.25, 0.5, 1, 2], ["0.10", "0.25", "0.50", "1", "2"])
a2.set_yticks(range(len(CEN)), [c[1] for c in CEN]); a2.invert_yaxis()
a2.set_xlabel("Odds ratio per SD of L1 centrality (log scale)")
a2.legend(handles=[Line2D([], [], marker="o", ls="", color="#333333", label="producers, grade, category"),
                   Line2D([], [], marker="o", ls="", color="#333333", mfc="white", label="+ AoA, frequency, typicality"),
                   Line2D([], [], marker="^", ls="", color="#333333", label="+ L1 lexical availability")],
          loc="lower left", title="Controls", title_fontsize=8)
letter(a2, "b")
fig.tight_layout()
fig.savefig(FIG / "main_fig5_overlap.png"); plt.close(fig)
print("main figures written to", FIG)
