"""figures_code.py — network figures and accumulation curves

Run from the project root after run_all.R:
    python python/figures_code.py
Needs: pandas, numpy, matplotlib, networkx.
Writes: figures/fig_networks_grade5_animals.png
        figures/figS_networks_all24.png
        figures/fig_accumulation_curves.png
"""
from pathlib import Path
import numpy as np, pandas as pd, networkx as nx
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patheffects as pe
from matplotlib.lines import Line2D

ROOT = Path(__file__).resolve().parent.parent   # repository root
OUT, FIG = ROOT / "outputs", ROOT / "figures"
FIG.mkdir(exist_ok=True)
plt.rcParams.update({"font.size": 9, "axes.titlesize": 9, "axes.labelsize": 9, "xtick.labelsize": 7,
                     "ytick.labelsize": 7, "legend.fontsize": 8, "axes.spines.top": False,
                     "axes.spines.right": False, "savefig.dpi": 400, "savefig.bbox": "tight",
                     "axes.titlelocation": "left"})
FOCAL, OTHER = "#1f5fa8", "#c9c9c9"
ES_C, EN_C = "#D55E00", "#0072B2"   # same language colours as the main figures

cl = pd.read_csv(OUT / "responses_clean.csv", dtype={"participant_stable_id": str})
nt = pd.read_csv(OUT / "norms_token_level.csv", usecols=["language", "category", "word_clean", "concept_es"]) \
       .drop_duplicates(["language", "category", "word_clean"])
nt["concept"] = nt.concept_es   # one concept per word (01_norms.R)
cmap_w = {(r.language, r.category, r.word_clean): r.concept for r in nt.itertuples()}
# label each word with its most frequent written form (accents restored, lower case)
_disp = cl.assign(form=cl.word_original.str.strip().str.lower()).groupby(["language", "category", "word_clean"]).form \
          .agg(lambda x: x.value_counts().index[0])
DISP = {k: v for k, v in _disp.items()}


def build(lang, grade, cat):
    d = cl[(cl.language == lang) & (cl.curso == grade) & (cl.category == cat)].sort_values(["participant_stable_id", "serial_position"])
    pairs = set()
    for pid, g in d.groupby("participant_stable_id"):
        w = g.word_clean.tolist()
        for a, b in zip(w[:-1], w[1:]):
            if a != b:
                pairs.add((pid,) + tuple(sorted((a, b))))
    e = pd.DataFrame(list(pairs), columns=["pid", "a", "b"]).groupby(["a", "b"]).size().reset_index(name="w")
    G = nx.Graph(); G.add_weighted_edges_from(e[["a", "b", "w"]].itertuples(index=False))
    nx.set_node_attributes(G, d.groupby("word_clean").participant_stable_id.nunique().to_dict(), "children")
    return G, d.participant_stable_id.nunique()


legend_h = [Line2D([], [], marker="o", ls="", color=FOCAL, label="concept produced in both languages"),
            Line2D([], [], marker="o", ls="", color=OTHER, label="concept produced in one language only")]

# ---- Figure: Grade 5 animals, Spanish vs English --------------------------------------
grade, cat = 5, "animales"
Ges, nes = build("espanol", grade, cat); Gen, nen = build("ingles", grade, cat)
conc_es = {n: cmap_w.get(("espanol", cat, n)) for n in Ges}
conc_en = {n: cmap_w.get(("ingles", cat, n)) for n in Gen}
shared = set(conc_es.values()) & set(conc_en.values()) - {None}
pos_es = nx.kamada_kawai_layout(Ges)
es_by_c = {}
for n, c in conc_es.items():
    if c is not None and c not in es_by_c:
        es_by_c[c] = n
rng = np.random.default_rng(3)
pos_en = {n: np.array(pos_es[es_by_c[c]]) for n, c in conc_en.items() if c in shared}
for n in Gen:
    if n not in pos_en:
        nb = [pos_en[m] for m in Gen.neighbors(n) if m in pos_en]
        pos_en[n] = (np.mean(nb, axis=0) if nb else np.mean(list(pos_en.values()), axis=0)) + rng.normal(0, 0.06, 2)
center = np.mean(np.array(list(pos_es.values())), axis=0)


def draw(ax, G, pos, concmap, title, letter, n_children, nlab=6, lang=None, cat=None):
    w = np.array([d["weight"] for *_, d in G.edges(data=True)])
    nx.draw_networkx_edges(G, pos, ax=ax, width=0.2 + 0.3 * w, edge_color="#a0a0a0", alpha=0.35)
    nodes = sorted(G, key=lambda n: concmap.get(n) in shared)
    nx.draw_networkx_nodes(G, pos, nodelist=nodes, ax=ax, linewidths=0.3, edgecolors="white",
                           node_color=[FOCAL if concmap.get(n) in shared else OTHER for n in nodes],
                           node_size=[5 + 3.5 * G.nodes[n].get("children", 1) for n in nodes])
    placed = []
    for n in [n for n, _ in sorted(G.degree(weight="weight"), key=lambda t: -t[1])[:nlab]]:
        p = np.array(pos[n]); a0 = np.arctan2(*(p - center)[::-1])
        for k in range(24):
            ang = a0 + ((-1) ** k) * (k // 2) * 0.35
            cand = p + 0.6 * np.array([np.cos(ang), np.sin(ang)])
            if all(np.hypot(*(cand - q)) > 0.32 for q in placed):
                break
        placed.append(cand)
        ax.annotate(DISP.get((lang, cat, n), n), p, xytext=cand, fontsize=7, ha="center", va="center",
                    arrowprops=dict(arrowstyle="-", lw=0.4, color="#555555"),
                    path_effects=[pe.withStroke(linewidth=2, foreground="white")])
    ax.set_title(f"{title}\n{G.number_of_nodes()} words, {G.number_of_edges()} edges, {n_children} children", pad=4)
    ax.set_axis_off()
    ax.text(-0.07, 1.13, letter, transform=ax.transAxes, fontweight="bold", fontsize=10, va="bottom")


allp = np.array(list(pos_es.values()))
fig, axes = plt.subplots(1, 2, figsize=(7.2, 3.6))
for ax in axes:
    ax.set_xlim(allp[:, 0].min() - 0.3, allp[:, 0].max() + 0.3); ax.set_ylim(allp[:, 1].min() - 0.3, allp[:, 1].max() + 0.3)
draw(axes[0], Ges, pos_es, conc_es, "Spanish (L1), Grade 5, animals", "a", nes, lang="espanol", cat=cat)
draw(axes[1], Gen, pos_en, conc_en, "English (L2), Grade 5, animals", "b", nen, lang="ingles", cat=cat)
fig.legend(handles=legend_h, loc="lower center", ncol=2, frameon=False, bbox_to_anchor=(0.5, 0.0))
fig.subplots_adjust(wspace=0.12, bottom=0.06, top=0.84)
fig.savefig(FIG / "fig_networks_grade5_animals.png"); plt.close(fig)

# ---- Supplementary: all 24 networks ---------------------------------------------------
cats = [("animales", "Animals"), ("frutas", "Fruits & vegetables"), ("cuerpo", "Body parts"), ("ropa", "Clothing")]
cols = [("espanol", 4), ("ingles", 4), ("espanol", 5), ("ingles", 5), ("espanol", 6), ("ingles", 6)]
fig, axes = plt.subplots(4, 6, figsize=(7.2, 6.4))
for i, (cat, catlab) in enumerate(cats):
    for j, (lang, g) in enumerate(cols):
        ax = axes[i, j]
        G, _ = build(lang, g, cat)
        other = "ingles" if lang == "espanol" else "espanol"
        Go, _ = build(other, g, cat)
        cm = {n: cmap_w.get((lang, cat, n)) for n in G}
        co = {cmap_w.get((other, cat, n)) for n in Go} - {None}
        pos = nx.kamada_kawai_layout(G)
        nx.draw_networkx_edges(G, pos, ax=ax, width=0.15, edge_color="#a0a0a0", alpha=0.4)
        nodes = sorted(G, key=lambda n: cm.get(n) in co)
        nx.draw_networkx_nodes(G, pos, nodelist=nodes, ax=ax, linewidths=0,
                               node_color=[FOCAL if cm.get(n) in co else OTHER for n in nodes],
                               node_size=[1 + 0.8 * G.nodes[n].get("children", 1) for n in nodes])
        ax.set_axis_off(); ax.margins(0.05)
        ax.text(0.5, -0.02, f"{G.number_of_nodes()} nodes, {G.number_of_edges()} edges", transform=ax.transAxes, ha="center", va="top", fontsize=7)
        if i == 0:
            ax.set_title(f"{'Spanish' if lang == 'espanol' else 'English'}\nGrade {g}", loc="center", fontsize=8)
        if j == 0:
            ax.text(-0.12, 0.5, catlab, transform=ax.transAxes, rotation=90, ha="right", va="center", fontsize=9)
fig.legend(handles=legend_h, loc="lower center", ncol=2, frameon=False, bbox_to_anchor=(0.5, -0.01), fontsize=8)
fig.subplots_adjust(wspace=0.08, hspace=0.25, bottom=0.06, top=0.93, left=0.06, right=0.99)
fig.savefig(FIG / "figS_networks_all24.png"); plt.close(fig)

# ---- Accumulation curves --------------------------------------------------------------
acc = pd.read_csv(OUT / "net_accumulation_curves.csv")
fig, axes = plt.subplots(3, 4, figsize=(7.2, 5.4), sharey="col")
for j, (cat, catlab) in enumerate(cats):
    for i, g in enumerate([4, 5, 6]):
        ax = axes[i, j]
        for lang, c in [("espanol", ES_C), ("ingles", EN_C)]:
            d = acc[(acc.language == lang) & (acc.curso == g) & (acc.category == cat)]
            ax.fill_between(d.transitions, d.nodes_lo, d.nodes_hi, color=c, alpha=0.2, lw=0)
            ax.plot(d.transitions, d.nodes_mean, color=c, lw=1.2)
        ax.margins(x=0.02)
        if i == 0: ax.set_title(catlab)
        if j == 0: ax.set_ylabel(f"Grade {g}\ndistinct words")
        if i == 2: ax.set_xlabel("transitions")
axes[0, 0].text(0.04, 0.95, "Spanish (L1)", color=ES_C, transform=axes[0, 0].transAxes, fontsize=8, va="top")
axes[0, 0].text(0.04, 0.83, "English (L2)", color=EN_C, transform=axes[0, 0].transAxes, fontsize=8, va="top")
fig.tight_layout(h_pad=0.6, w_pad=0.6)
fig.savefig(FIG / "fig_accumulation_curves.png"); plt.close(fig)
print("figures written to", FIG)
