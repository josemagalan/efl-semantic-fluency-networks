// build_supplementary.js — Supplementary Material
// Run from the repository root:  node supplementary/build_supplementary.js
// Reads outputs/supp_tables/tables.json and figures/*.png; writes
// Lexical_NETWORK_L1_L2_Supplementary_R1.docx
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, ImageRun,
  AlignmentType, WidthType, BorderStyle, HeadingLevel, PageBreak, ShadingType,
} = require("docx");

const HERE = path.join(__dirname, "..");   // repository root
const T = JSON.parse(fs.readFileSync(path.join(HERE, "outputs/supp_tables/tables.json"), "utf8"));
const FONT = "Calibri";
const TABLE_W = 9360; // 6.5 in

const p = (text, opts = {}) => new Paragraph({
  spacing: { after: 120, line: 276 },
  alignment: opts.align || AlignmentType.JUSTIFIED,
  children: (Array.isArray(text) ? text : [text]).map(t => typeof t === "string" ? new TextRun({ text: t, font: FONT, size: 22 }) : t),
});
const it = (t) => new TextRun({ text: t, italics: true, font: FONT, size: 22 });
const h1 = (t) => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun({ text: t })] });
const h2 = (t) => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun({ text: t })] });
const caption = (label, text) => new Paragraph({
  spacing: { before: 200, after: 80 }, keepNext: true,
  children: [new TextRun({ text: label + ". ", bold: true, font: FONT, size: 20 }), new TextRun({ text, font: FONT, size: 20 })],
});

const thin = { style: BorderStyle.SINGLE, size: 4, color: "808080" };
const none = { style: BorderStyle.NONE, size: 0, color: "FFFFFF" };
function table(key) {
  const t = T[key];
  const n = t.cols.length;
  // first column wider, rest equal
  const first = Math.round(TABLE_W * (n > 6 ? 0.2 : 0.26));
  const rest = Math.floor((TABLE_W - first) / (n - 1));
  const widths = [first, ...Array(n - 1).fill(rest)];
  widths[n - 1] += TABLE_W - widths.reduce((a, b) => a + b, 0);
  const size = n > 7 ? 15 : 16;
  const cell = (text, w, header, lastRow) => new TableCell({
    width: { size: w, type: WidthType.DXA },
    margins: { top: 40, bottom: 40, left: 70, right: 70 },
    borders: { top: header ? thin : none, bottom: (header || lastRow) ? thin : none, left: none, right: none },
    shading: header ? { type: ShadingType.CLEAR, color: "auto", fill: "F2F2F2" } : undefined,
    children: [new Paragraph({ children: [new TextRun({ text: String(text), bold: header, font: FONT, size })] })],
  });
  const rows = [new TableRow({ tableHeader: true, children: t.cols.map((c, i) => cell(c, widths[i], true, false)) })];
  t.rows.forEach((r, k) => rows.push(new TableRow({ cantSplit: true, children: r.map((c, i) => cell(c, widths[i], false, k === t.rows.length - 1)) })));
  return [caption("Supplementary Table " + key, t.title), new Table({ width: { size: TABLE_W, type: WidthType.DXA }, columnWidths: widths, rows }), p("")];
}
function figure(file, label, text) {
  const buf = fs.readFileSync(path.join(HERE, "figures", file));
  const w = buf.readUInt32BE(16), h = buf.readUInt32BE(20);
  const widthPx = 620; // ~6.45 in at 96 dpi
  return [
    new Paragraph({ alignment: AlignmentType.CENTER, keepNext: true, children: [new ImageRun({ type: "png", data: buf, transformation: { width: widthPx, height: Math.round(widthPx * h / w) } })] }),
    caption(label, text), p(""),
  ];
}
const pb = () => new Paragraph({ children: [new PageBreak()] });

const body = [
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 120 }, children: [new TextRun({ text: "Supplementary Material", bold: true, font: FONT, size: 32 })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 360 }, children: [new TextRun({ text: "Spanish children’s L2 semantic fluency reveals restricted lexical-semantic exploration and L1-based conceptual anchoring", italics: true, font: FONT, size: 24 })] }),
  p("This supplement documents the lexical norms and corpus preparation (S1–S2), the full statistical models (S3), the lexical-property analyses (S4), the network analyses with control for network size and the network figures (S5–S6), the L1–L2 conceptual-overlap models (S7) and the exploratory analyses of communities, word roles and thematic maps (S8). The response data are deposited in RIUBU, the institutional repository of the University of Burgos; the R and Python scripts that produce every table and figure are available in the project’s public GitHub repository (https://github.com/josemagalan/efl-semantic-fluency-networks)."),

  h1("S1. Lexical norms"),
  p("To compare lexical properties across languages on a common scale, every response was assigned the norms of its Spanish concept. Spanish responses were matched directly (with a plural-to-singular fallback). English responses were mapped to their Spanish translation equivalent using the translation pairs listed in Moreno-Martínez et al. (2014) and Izura et al. (2005) and, for words not listed there, a dictionary of equivalents compiled by the authors. When an English word had more than one Spanish candidate (e.g., ear: oído, oreja), it was assigned the candidate produced by most Spanish-speaking children in the same category (oreja); this single concept was used for norms, networks, overlap and communities alike. English responses that were not category members or not words (e.g., juice, salad, had) received no equivalent and were excluded (S2). The primary coding takes age of acquisition (AoA) from Alonso et al. (2015; subjective estimates in years), lexical frequency from SUBTLEX-ESP (Cuetos et al., 2011; log frequency as given in Alonso et al.’s file), and familiarity and typicality from Moreno-Martínez et al. (2014). Two sensitivity codings were used for AoA: S1, the AoA ratings of Moreno-Martínez et al. (2014; 1–7 scale) for both languages through the same concept mapping; and S2, language-native norms (Alonso et al., 2015, for Spanish words; the Glasgow Norms, Scott et al., 2019, for English words), each standardised within its full published norm (Table S1)."),
  p("Because the primary values come from a single Spanish-speaking reference population, cross-language contrasts compare the concepts that children produced in each language, not language-specific ratings of word forms. They therefore do not index when English word forms were learned by Spanish-speaking children; no L2-specific AoA norms exist for this population, and this is acknowledged as a limitation. Coverage was high in both languages (Table S2)."),
  ...table("S1"), ...table("S2"),

  h1("S2. Corpus preparation"),
  p("Responses were transcribed in production order, one word per serial position; minor misspellings were accepted when the intended word was unambiguous. Within-task repetitions were removed before all analyses, so productivity counts unique valid responses and repeated words contribute no nodes or transitions. English responses that were not category members or not words were also excluded (Table S3). The second category is coded as fruits and vegetables (Spanish: frutas y verduras) in the study's coding scheme; vegetables accounted for about one third of the responses in both languages and were treated as valid responses (Table S3)."),
  ...table("S3"),

  pb(), h1("S3. Mixed-effects models"),
  p("Models were fitted with lme4 (Bates et al., 2015); contrasts and slopes were obtained with emmeans using asymptotic degrees of freedom. Table S4 gives the full productivity model, including the language × grade × category interaction and the random-effect variance, and Table S5 its language contrasts by grade, by category and in each cell; the three-way interaction was tested against a model with all two-way interactions. Table S6 describes individual variation. Tables S7–S8 report the serial-position models of AoA: the Spanish–English difference in the slope is shown for the primary coding and for the two sensitivity codings, together with the values obtained with the AoA coding used in the original submission, which mixed rating scales and years. Because the language × grade × position terms were not significant (Table S8), Table S7 also gives the difference averaged over grades: AoA rose more steeply across serial positions in Spanish than in English (primary coding, 0.24 years per 10 positions, p < .001), with the same direction under both sensitivity codings."),
  ...table("S4"), ...table("S5"), ...table("S6"), ...table("S7"), ...table("S8"),

  h1("S4. Lexical properties of the words produced"),
  p("Because AoA, frequency, familiarity and typicality are properties of the word, a model with a random intercept for word has no residual within-word variance and is not identifiable. Language differences were therefore estimated in two ways: at the level of response tokens with a random intercept for child (A), and at the level of word types within each grade × category (B). Across properties and specifications, English responses corresponded to earlier-acquired, more frequent, more familiar and more typical concepts (Table S9)."),
  ...table("S9"),

  pb(), h1("S5. Network size: robustness analyses"),
  p("Raw metrics of networks with different numbers of nodes are not directly comparable. Four complementary controls were used. First, the transition-matched and child-matched resampling of the main text was repeated with 1,000 iterations (Table S10). Second, both networks of each grade × category were restricted to an identical node set, the Spanish concepts produced in both languages (Table S11; cf. Borodkin et al., 2016; Kenett et al., 2013). Third, metrics were normalised against degree-preserving and Erdős–Rényi null models (Table S12; Humphries & Gurney, 2008; van Wijk et al., 2010). Fourth, whole Spanish sequences were added in random order until the Spanish network reached the English number of nodes, and accumulation curves related distinct words to the number of transitions (Table S13; Figure S1). Results were reproduced with window-based networks (Table S14)."),
  p("With identical node sets, density, local clustering and path length did not differ between languages, whereas modularity remained higher in Spanish. Clustering relative to random graphs and small-worldness were also higher in Spanish, but these ratios increase with network size (the clustering of an equivalent random graph falls as the number of nodes grows), so they are not taken as evidence of a structural difference between languages. The higher raw density and clustering of the English networks therefore reflect their smaller size. Matching node counts by subsampling children equates size but also reduces the number of children contributing to the Spanish network; it is reported for completeness and to show how few Spanish sequences cover the English vocabulary."),
  ...table("S10"), ...table("S11"), ...table("S12"), ...table("S13"), ...table("S14"),
  ...figure("fig_accumulation_curves.png", "Supplementary Figure S1", "Accumulation of distinct words with the number of transitions, by grade (rows) and category (columns). Children’s complete sequences were added in random order (200 orders); lines show the mean and bands the 2.5th–97.5th percentiles. Curves end at the smallest total number of transitions reached across orders."),

  pb(), h1("S6. Transition networks"),
  ...figure("figS_networks_all24.png", "Supplementary Figure S2", "The 24 transition networks (language × grade × category). Nodes are words; edges join responses written consecutively by a child (all edges shown). Node size is proportional to the number of children who wrote the word; blue nodes are concepts that also occur in the other language’s network for the same grade and category. Each network has its own Kamada–Kawai layout."),

  pb(), h1("S7. L1–L2 conceptual overlap and L1 centrality"),
  p("The English → Spanish concept mapping of S1 was used to determine, for each Spanish concept in each Spanish network, whether and by how many children of the same grade it was produced in English (Table S15). Table S16 reports the proportion-of-producers models for strength, degree, eigenvector centrality and PageRank, with and without concept-level lexical controls, and for eigenvector centrality and PageRank with window-based networks. Eigenvector centrality and PageRank in the Spanish network predicted the proportion of children who produced the concept in English, beyond the number of Spanish producers, grade, category and the concept’s AoA, frequency and typicality. As a sensitivity analysis, the models were also fitted with the concept’s lexical availability in Spanish, which weights each producer by the position at which the concept was produced (López Chávez and Strassburger’s formula; see Callealta & Gallego, 2016). Eigenvector centrality and this availability index were almost collinear (r = .94); with both in the model, the centrality effect could not be distinguished from availability (Table S16), so the present data do not separate a concept’s position in the L1 network from how readily and how early it is retrieved in L1."),
  ...table("S15"), ...table("S16"),

  pb(), h1("S8. Communities, word roles and thematic maps (exploratory)"),
  p("Communities were detected with the Louvain algorithm (Blondel et al., 2008), run 100 times per network; the partition with the highest modularity was retained (mean normalised mutual information between runs and that partition: 0.78 in Spanish and 0.80 in English). Word roles followed Guimerà and Amaral (2005a, 2005b): within-community strength z and participation coefficient P, with hubs defined as z ≥ 2.5 and connectors as P > 0.62. Community and role measures were compared on the observed networks and on identical node sets, with the same vertex set as Table S11 (shared concepts with no transition to another shared concept are kept as isolated nodes and are not counted as communities; Table S17). These community and role analyses are descriptive: they are not needed for the main conclusions and were not used to test hypotheses."),
  p("In the observed networks, Spanish had more communities and a smaller largest community than English. With identical node sets these differences disappeared, whereas modularity remained higher in Spanish. Hubs were rare and their proportion did not differ between languages. The proportion of connectors did not differ in the observed networks; with identical node sets it was higher in English (0.39 vs. 0.29). Community counts and sizes therefore track network size, and the robust community-level difference between languages is the higher modularity of the Spanish networks."),
  h2("Thematic maps"),
  p("Thematic maps adapt the centrality–density diagram of co-word analysis (Callon et al., 1991; Cobo et al., 2011) to semantic-fluency communities. Centrality is the summed weight of a community’s links to other communities, and density its internal link weight per word. To make networks of different size comparable, both were converted to percentile ranks within each network, so that every network spans the same axes and the quadrants (motor, basic, niche and peripheral themes) are defined at the 50th percentile. Figure S3 shows the communities of all categories by grade and language. The share of communities in the motor quadrant was similar in the two languages and did not change systematically with grade."),
  p("Evolution across grades was quantified by comparing the partitions of consecutive grades within language and category (Table S18): by normalised mutual information, the partitions of the Spanish networks were more similar from one grade to the next than those of the English networks, whereas the overlap of each community with its best match in the next grade was similar in the two languages. Correspondence between languages was assessed by matching each English community with the Spanish community of the same grade and category that shared most concepts (Table S19). Correspondence was mostly low at the community level (71% of English communities), although close to half of the concepts of an English community fell within a single Spanish community, and matched communities fell in the same thematic quadrant in 44% of the cases. The 15 English communities with medium or high correspondence are linked to their Spanish counterparts in Figure S3; in 12 of these 15 pairs both communities lie in the upper half of the density axis, and the 10 pairs that fall in the same quadrant are all motor themes built around the most frequently produced concepts (e.g., apple, banana, orange; hand, arm, leg). Because Louvain partitions of small networks are variable, these analyses are descriptive."),
  ...figure("figS_thematic_map_grade_language.png", "Supplementary Figure S3", "Thematic maps of Louvain communities by grade (rows) and language (columns), pooling the four categories. Axes are within-network percentile ranks of Callon centrality and density; the shaded upper-right quadrant contains motor themes. Point size is proportional to the number of words in the community and colour indicates the category. Lines join English communities to the Spanish community of the same grade and category with which they share most concepts, when the Jaccard index of their concept sets is at least .25, i.e. medium or high correspondence in Table S19 (15 of 52 English communities); line width increases with the Jaccard index. Each panel gives the share of communities in the motor quadrant."),
  ...table("S17"), ...table("S18"), ...table("S19"),

  pb(), h1("References"),
  ...[
    "Alonso, M. A., Fernández, A., & Díez, E. (2015). Subjective age-of-acquisition norms for 7,039 Spanish words. Behavior Research Methods, 47, 268–274. https://doi.org/10.3758/s13428-014-0454-2",
    "Bates, D., Mächler, M., Bolker, B., & Walker, S. (2015). Fitting linear mixed-effects models using lme4. Journal of Statistical Software, 67, 1–48. https://doi.org/10.18637/jss.v067.i01",
    "Blondel, V. D., Guillaume, J.-L., Lambiotte, R., & Lefebvre, E. (2008). Fast unfolding of communities in large networks. Journal of Statistical Mechanics: Theory and Experiment, 2008(10), P10008. https://doi.org/10.1088/1742-5468/2008/10/P10008",
    "Borodkin, K., Kenett, Y. N., Faust, M., & Mashal, N. (2016). When pumpkin is closer to onion than to squash: The structure of the second language lexicon. Cognition, 156, 60–70. https://doi.org/10.1016/j.cognition.2016.07.014",
    "Callealta Barroso, F. J., & Gallego Gallego, D. J. (2016). Medidas de disponibilidad léxica: comparabilidad y normalización. Boletín de Filología, 51(1), 39–92. https://doi.org/10.4067/S0718-93032016000100002",
    "Callon, M., Courtial, J. P., & Laville, F. (1991). Co-word analysis as a tool for describing the network of interactions between basic and technological research: The case of polymer chemistry. Scientometrics, 22, 155–205. https://doi.org/10.1007/BF02019280",
    "Cobo, M. J., López-Herrera, A. G., Herrera-Viedma, E., & Herrera, F. (2011). An approach for detecting, quantifying, and visualizing the evolution of a research field: A practical application to the Fuzzy Sets Theory field. Journal of Informetrics, 5(1), 146–166. https://doi.org/10.1016/j.joi.2010.10.002",
    "Cuetos, F., Glez-Nosti, M., Barbón, A., & Brysbaert, M. (2011). SUBTLEX-ESP: Spanish word frequencies based on film subtitles. Psicológica, 32, 133–143.",
    "Goñi, J., Arrondo, G., Sepulcre, J., Martincorena, I., Vélez de Mendizábal, N., Corominas-Murtra, B., Bejarano, B., Ardanza-Trevijano, S., Peraita, H., Wall, D. P., & Villoslada, P. (2011). The semantic organization of the animal category: Evidence from semantic verbal fluency and network theory. Cognitive Processing, 12(2), 183–196. https://doi.org/10.1007/s10339-010-0372-x",
    "Guimerà, R., & Amaral, L. A. N. (2005a). Cartography of complex networks: Modules and universal roles. Journal of Statistical Mechanics: Theory and Experiment, 2005(02), P02001. https://doi.org/10.1088/1742-5468/2005/02/P02001",
    "Guimerà, R., & Amaral, L. A. N. (2005b). Functional cartography of complex metabolic networks. Nature, 433, 895–900. https://doi.org/10.1038/nature03288",
    "Humphries, M. D., & Gurney, K. (2008). Network ‘small-world-ness’: A quantitative method for determining canonical network equivalence. PLoS ONE, 3(4), e0002051. https://doi.org/10.1371/journal.pone.0002051",
    "Izura, C., Hernández-Muñoz, N., & Ellis, A. W. (2005). Category norms for 500 Spanish words in five semantic categories. Behavior Research Methods, 37(3), 385–397. https://doi.org/10.3758/BF03192708",
    "Kenett, Y. N., Wechsler-Kashi, D., Kenett, D. Y., Schwartz, R. G., Ben-Jacob, E., & Faust, M. (2013). Semantic organization in children with cochlear implants: Computational analysis of verbal fluency. Frontiers in Psychology, 4, 543. https://doi.org/10.3389/fpsyg.2013.00543",
    "Moreno-Martínez, F. J., Montoro, P. R., & Rodríguez-Rojo, I. C. (2014). Spanish norms for age of acquisition, concept familiarity, lexical frequency, manipulability, typicality, and other variables for 820 words from 14 living/nonliving concepts. Behavior Research Methods, 46(4), 1088–1097. https://doi.org/10.3758/s13428-013-0435-x",
    "Scott, G. G., Keitel, A., Becirspahic, M., Yao, B., & Sereno, S. C. (2019). The Glasgow Norms: Ratings of 5,500 words on nine scales. Behavior Research Methods, 51, 1258–1270. https://doi.org/10.3758/s13428-018-1099-3",
    "van Wijk, B. C. M., Stam, C. J., & Daffertshofer, A. (2010). Comparing brain networks of different size and connectivity density using graph theory. PLoS ONE, 5(10), e13701. https://doi.org/10.1371/journal.pone.0013701",
  ].map(r => new Paragraph({ spacing: { after: 100 }, indent: { left: 360, hanging: 360 }, children: [new TextRun({ text: r, font: FONT, size: 20 })] })),
];

const doc = new Document({ creator: "José Manuel Galán", lastModifiedBy: "José Manuel Galán", title: "Supplementary Material",
  styles: {
    default: { document: { run: { font: FONT, size: 22 } } },
    paragraphStyles: [
      { id: "Heading1", name: "Heading 1", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FONT, size: 28, bold: true }, paragraph: { spacing: { before: 280, after: 140 }, keepNext: true, outlineLevel: 0 } },
      { id: "Heading2", name: "Heading 2", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FONT, size: 24, bold: true }, paragraph: { spacing: { before: 200, after: 100 }, keepNext: true, outlineLevel: 1 } },
    ],
  },
  sections: [{ properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 1440, bottom: 1440, left: 1440, right: 1440 } } }, children: body }],
});
Packer.toBuffer(doc).then(b => { fs.writeFileSync(path.join(HERE, "outputs", "Lexical_NETWORK_L1_L2_Supplementary_R1.docx"), b); console.log("written"); });
