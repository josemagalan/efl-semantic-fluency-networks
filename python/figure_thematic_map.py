"""figure_thematic_map.py — Supplementary Figure S3

Thematic maps of Louvain communities by grade (rows) and language (columns),
with faint lines joining corresponding L1-L2 communities (Jaccard >= .25).
Run after run_all.R (needs outputs/comm_thematic_map.csv and
outputs/comm_crosslanguage_correspondence.csv from 07_communities.R):
    python python/figure_thematic_map.py
Needs: pandas, matplotlib.
Writes: figures/figS_thematic_map_grade_language.png
"""
from pathlib import Path
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.patches import ConnectionPatch

ROOT = Path(__file__).resolve().parent.parent   # repository root
OUT, FIG = ROOT / "outputs", ROOT / "figures"
FIG.mkdir(exist_ok=True)
plt.rcParams.update({"font.size": 9, "axes.titlesize": 9, "axes.labelsize": 9, "xtick.labelsize": 7,
                     "ytick.labelsize": 7, "legend.fontsize": 8, "legend.frameon": False,
                     "axes.spines.top": False, "axes.spines.right": False,
                     "xtick.direction": "out", "ytick.direction": "out",
                     "axes.titlelocation": "left", "axes.titleweight": "normal",
                     "savefig.dpi": 400, "savefig.bbox": "tight",
                     "pdf.fonttype": 42, "ps.fonttype": 42})
tm = pd.read_csv(OUT / "comm_thematic_map.csv"); cr = pd.read_csv(OUT / "comm_crosslanguage_correspondence.csv")
CATC = {"animales": "#1f5fa8", "frutas": "#d9822b", "cuerpo": "#3a9a5b", "ropa": "#8e5ba8"}
CATL = {"animales": "Animals", "frutas": "Fruits & veg.", "cuerpo": "Body parts", "ropa": "Clothing"}
pos = {(r.language, r.curso, r.category, r.community): (r.centrality_pct, r.density_pct) for r in tm.itertuples()}
links = cr[cr.jaccard >= 0.25]
print("links drawn:", len(links), "of", len(cr)); print(links.groupby("curso").size())
fig, axes = plt.subplots(3, 2, figsize=(7.2, 8.4), sharex=True, sharey=True)
for i, g in enumerate([4, 5, 6]):
    for j, (lang, lab) in enumerate([("espanol", "Spanish (L1)"), ("ingles", "English (L2)")]):
        ax = axes[i, j]
        ax.fill_between([0.5, 1.02], 0.5, 1.08, color="#e7f1e7", zorder=0, lw=0)
        ax.axhline(0.5, color="#999999", lw=0.6, zorder=1); ax.axvline(0.5, color="#999999", lw=0.6, zorder=1)
        d = tm[(tm.language == lang) & (tm.curso == g)]
        for cat, c in CATC.items():
            dd = d[d.category == cat]
            ax.scatter(dd.centrality_pct, dd.density_pct, s=8 + 3.2 * dd.n_words, color=c, alpha=0.8, edgecolor="white", lw=0.4, zorder=3)
        qp = d.quadrant.value_counts(normalize=True)
        ax.text(0.98, 0.02, f"motor {qp.get('motor',0):.0%} of {len(d)} communities", transform=ax.transAxes, ha="right", va="bottom", fontsize=7, color="#444444")
        ax.text(0.98, 0.985, "motor themes", transform=ax.transAxes, fontsize=7, color="#3a7a3a", ha="right", va="top")
        ax.set_xlim(-0.02, 1.02); ax.set_ylim(-0.02, 1.08)
        if i == 0: ax.set_title(lab, loc="left")
        if j == 0: ax.set_ylabel(f"Grade {g}\ndensity (percentile)")
        if i == 2: ax.set_xlabel("centrality (percentile)")
    for r in links[links.curso == g].itertuples():
        a = pos[("espanol", g, r.category, r.es_community)]; b = pos[("ingles", g, r.category, r.en_community)]
        con = ConnectionPatch(xyA=a, coordsA=axes[i, 0].transData, xyB=b, coordsB=axes[i, 1].transData,
                              color=CATC[r.category], alpha=0.35, lw=0.5 + 2.5 * r.jaccard, zorder=2)
        fig.add_artist(con)
a0 = axes[0, 0]
a0.text(0.02, 0.985, "niche", transform=a0.transAxes, fontsize=7, color="#777777", ha="left", va="top")
a0.text(0.98, 0.455, "basic", transform=a0.transAxes, fontsize=7, color="#777777", ha="right", va="top")
a0.text(0.02, 0.455, "peripheral", transform=a0.transAxes, fontsize=7, color="#777777", ha="left", va="top")
h = [Line2D([], [], marker="o", ls="", color=c, label=CATL[k]) for k, c in CATC.items()] + \
    [Line2D([], [], color="#888888", alpha=0.5, lw=1.5, label="L1–L2 correspondence (Jaccard ≥ .25)")]
fig.legend(handles=h, loc="lower center", ncol=5, frameon=False, bbox_to_anchor=(0.5, 0.0), fontsize=7)
fig.tight_layout(rect=(0, 0.03, 1, 1), h_pad=0.8, w_pad=1.6)
# Methods:
# 1. Cleaned corpus; adjacent-transition network per language x grade x category; Louvain run 100 times and the highest-modularity partition kept.
# 2. For each community: Callon centrality = summed weight of its links to other communities; Callon density = internal link weight per word x 100.
# 3. Both converted to percentile ranks within their own network, so networks of different size share the same 0-1 axes; quadrants split at 0.5 (upper right = motor themes).
# 4. Point size = number of words in the community; colour = semantic category.
# 5. Lines join each English community to the Spanish community of the same grade and category that shares most concepts (English words mapped to Spanish concepts), drawn only when the Jaccard index of their concept sets is >= .25; line width grows with the Jaccard index.
fig.savefig(FIG / "figS_thematic_map_grade_language.png")
plt.close(fig)
