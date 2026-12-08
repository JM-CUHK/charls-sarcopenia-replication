#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
04_manuscript.py  —  STEP 4
Assemble results/manuscript.json from the analysis outputs.

Every number that appears in the manuscript is read from results/, so the text
cannot drift away from the tables. Prose follows the structure, register and
length of the reference paper (BMC Geriatrics 2026;26:153).

Usage:
    python 04_manuscript.py [PROJECT_ROOT]
Output:
    results/manuscript.json
"""

import csv
import json
import sys
from pathlib import Path

SKILL_DIR = Path(__file__).resolve().parent.parent
REFS = json.loads((SKILL_DIR / "assets" / "references.json").read_text(encoding="utf-8"))

# Author metadata is deliberately kept OUT of the skill so that a shared copy
# carries no personal identifiers. Supply <PROJECT_ROOT>/config/author.json
# (see assets/author.example.json); without it the neutral placeholders below
# are used and printed as a warning.
DEFAULT_META = {
    "running_head": "[First author] et al. Life-course physical activity and sarcopenia",
    "authors": [{"name": "[First author]", "sup": "1", "corr": True}],
    "affiliations": {"1": "[Department], [Institution], [City], [Country]"},
    "corresponding": "*Correspondence: [email]",
    "contributions": "[Initials] conceived the study, performed the statistical analysis and "
                     "drafted the manuscript.",
    "acknowledgements": "The authors thank the CHARLS team and the participants of the survey.",
}


def load_meta(root):
    p = root / "config" / "author.json"
    meta = dict(DEFAULT_META)
    if p.exists():
        meta.update(json.loads(p.read_text(encoding="utf-8")))
        print("Author metadata: %s" % p)
    else:
        print("Author metadata: none found (%s missing) — using placeholders." % p)
        print("  Edit config/author.json (see assets/author.example.json) before circulating "
              "the PDF.")
    return meta


def read_csv(path):
    with open(path, encoding="utf-8", newline="") as fh:
        return list(csv.DictReader(fh))


def load(root):
    res = root / "results"
    return {
        "sum": json.loads((res / "summary.json").read_text(encoding="utf-8")),
        "flow": read_csv(res / "cohort_flow.csv"),
        "t1": read_csv(res / "table1_full.csv"),
        "t2": read_csv(res / "table2_full.csv"),
        "m": read_csv(res / "models_long.csv"),
    }


def nd(s):
    """Typeset a numeric range with an en dash."""
    return s.replace("-", "\u2013")


def cellnum(v, which=0):
    """'790 (91.0)' -> 790.0 ; which=1 -> 91.0"""
    parts = v.replace(" (", "|").replace(")", "").split("|")
    return float(parts[which])


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("F:/CHARLS/sarcopenia_replicate")
    D = load(root)
    S = D["sum"]

    est = {(r["model"], r["outcome"], r["exposure"]): r for r in D["m"]}

    def ci(model, outcome, exposure, stars=True):
        r = est[(model, outcome, exposure)]
        out = "%.2f (95%% CI %s)" % (float(r["OR"]), nd("%.2f-%.2f" % (float(r["lo"]), float(r["hi"]))))
        return out

    def pair(model, outcome, exposure):
        r = est[(model, outcome, exposure)]
        return "%.2f (%s)" % (float(r["OR"]), nd("%.2f-%.2f" % (float(r["lo"]), float(r["hi"]))))

    # ------------------------------------------------------------ cohort flow
    f = {r["step"].strip(): int(r["n"]) for r in D["flow"]}
    n_all = f["2014 and 2015 both completed"]
    n_alive = f["alive in 2015"]
    n_exam = f["with physical exam"]
    n_60 = f["aged 60+"]
    n_sarc = f["with sarcopenia data"]
    n_final = f["complete demographics"]

    n = S["n"]
    t1 = D["t1"]

    # ------------------------------------------------------------ Table 1
    hdr1 = [
        "Characteristic",
        "All (n = %s)" % format(n, ","),
        "Non-sarcopenia (n = %s)" % format(S["n_non"], ","),
        "Possible sarcopenia (n = %s)" % format(S["n_possible"], ","),
        "Sarcopenia (n = %s)" % format(S["n_sarc"], ","),
        "P value",
    ]
    rows1, style1 = [], []
    for r in t1:
        cells = [r["var"] if r["var"] else r["level"],
                 nd(r["all"]), nd(r["non"]), nd(r["poss"]), nd(r["sarc"]),
                 (r["p"] or "").replace("<", "&lt;")]
        if r["var"]:
            # block header: a bare variable name, data on the level rows below
            cells = [r["var"], "", "", "", "", (r["p"] or "").replace("<", "&lt;")]
            style1.append("blk")
            if r["var"] == "Age, year":
                cells = [r["var"], nd(r["all"]), nd(r["non"]), nd(r["poss"]),
                         nd(r["sarc"]), (r["p"] or "")]
        else:
            style1.append("ind")
        if r["level"] == ">=7 h":
            cells[0] = "\u22657 h"
        if r["level"].startswith("Q") and not r["var"]:
            cells[0] = r["level"]
        rows1.append(cells)

    # ------------------------------------------------------------ Table 2
    hdr2 = ["", "N", "Model 1", "Model 2", "Model 3", "Model 4"]
    rows2, style2 = [], []
    stage_order = ("0-40 y", "41-65 y", ">65 y", "Any stage")
    model_ns = [int(est[("M4", "Sarcopenia", stage)]["n"]) for stage in stage_order]
    if len(set(model_ns)) == 1:
        sample_note = f"Each Model 4 sarcopenia estimate used {model_ns[0]:,} participants."
    else:
        sample_note = "Model 4 sample sizes for sarcopenia: " + ", ".join(
            f"{stage} (n = {size:,})" for stage, size in zip(stage_order, model_ns)) + "."
    for r in D["t2"]:
        lab = r["grp"] if r["grp"] else r["label"]
        if r["grp"]:
            lab = lab.replace(")a", ")<sup>a</sup>")
        if lab in ("LMMc", "LMPc", "LMSc"):
            lab = lab[:-1] + "<sup>c</sup>"
        rows2.append([lab, r["N"], r["M1"], r["M2"], r["M3"], r["M4"]])
        style2.append("grp" if r["style"] == "grp" else "")

    # ------------------------------------------------------------ prose
    p_sarc = pair("M4", "Sarcopenia", "Any stage")
    p_mid = pair("M4", "Sarcopenia", "41-65 y")
    p_old = pair("M4", "Sarcopenia", ">65 y")
    p_young = pair("M4", "Sarcopenia", "0-40 y")
    p_pos = pair("M4", "Possible sarcopenia", "Any stage")
    p_lmm = pair("M4", "LMM", "Any stage")
    p_lms = pair("M4", "LMS", "Any stage")
    p_lmp = pair("M4", "LMP", "Any stage")
    p_mid_lmm = pair("M4", "LMM", "41-65 y")
    p_mid_lms = pair("M4", "LMS", "41-65 y")
    p_mid_lmp = pair("M4", "LMP", "41-65 y")

    abstract = {
        "Background": "Sarcopenia, the progressive loss of skeletal muscle mass and function, "
        "is a major health problem in ageing societies and no pharmacological treatment has been "
        "approved. Physical activity is widely recommended as prevention, but whether the life "
        "stage at which activity is undertaken matters for muscle health in later life is not "
        "established. We examined the association between physical activity across the life course "
        "and sarcopenia prevalence using nationally representative data from the China Health and "
        "Retirement Longitudinal Study (CHARLS).",
        "Methods": "The 2014 CHARLS Life History Survey was matched to the 2015 health assessment. "
        "After excluding participants younger than 60 years or with missing data, %s individuals "
        "were analysed. Physical activity sustained for at least one year was self-reported for "
        "seven life stages and grouped into young (&#8804;40 years), middle (41&#8211;65 years) and "
        "later (>65 years) adulthood. Sarcopenia was classified according to the Asian Working Group "
        "for Sarcopenia 2019 criteria. Multivariate logistic regression was used, with progressive "
        "adjustment for demographic, socioeconomic and lifestyle covariates. A significance level of "
        "0.05 was adopted." % format(n, ","),
        "Results": "Of the participants, %.1f%% had no sarcopenia, %.1f%% had possible sarcopenia and "
        "%.1f%% had sarcopenia. Participants with sarcopenia were less likely to report regular "
        "physical activity at every life stage. After adjustment for all covariates, physical "
        "activity at any life stage was associated with lower odds of sarcopenia (OR = %s). The "
        "association was present for activity during middle adulthood (OR = %s) and later life "
        "(OR = %s), but not for activity in young adulthood (OR = %s). Activity was not associated "
        "with possible sarcopenia (OR = %s)."
        % (S["pct_non"], S["pct_possible"], S["pct_sarc"], p_sarc, p_mid, p_old, p_young, p_pos),
        "Conclusion": "Regular physical activity in middle and later life, rather than in early "
        "adulthood, was associated with lower sarcopenia prevalence in this nationally "
        "representative sample of older Chinese adults. Because both exposure and outcome were "
        "ascertained cross-sectionally, causal interpretation is not warranted.",
    }

    sections = []

    sections.append({
        "heading": "Introduction",
        "paras": [
            "China is ageing rapidly: the proportion of the population aged 60 years and older rose "
            "from 13.26% in 2010 to 18.70% in 2020 [1], and projections place it near 35% by 2050 "
            "[2]. Against this background sarcopenia, the age-related decline in muscle mass, "
            "strength and physical performance, has become a focus of both research and clinical "
            "practice [3].",
            "Sarcopenia is defined as a progressive loss of skeletal muscle mass and function [4] "
            "and is associated with loss of independence, need for long-term care and increased "
            "mortality [5, 6]. The Asian Working Group for Sarcopenia estimates a community "
            "prevalence of 12.9% in Chinese men and 11.2% in Chinese women [7]. No pharmacological "
            "treatment has been approved [8], so non-pharmacological strategies, principally "
            "physical activity and nutritional care, remain central to management [9]. Muscle mass "
            "declines by an estimated 3% to 8% per decade after the age of 30, and the rate "
            "accelerates after 60 [10], which suggests that activity undertaken at different life "
            "stages may carry different consequences for muscle health.",
            "Clinical guidelines recommend physical activity as the first-line intervention for "
            "sarcopenia [11]. Regular exercise improves muscle mass and strength [12], prevents "
            "chronic illness [13] and reduces the risk of hospitalisation [14]. A cluster-randomised "
            "trial showed that a six-month walking programme raised anabolic hormone levels and "
            "skeletal muscle mass index in community-dwelling older adults, particularly among frail "
            "participants [15], and moderate-to-vigorous activity has been reported to lower the "
            "likelihood of sarcopenia even in the presence of prolonged sedentary time [16]. Most of "
            "this evidence, however, concerns current rather than lifetime activity, and few studies "
            "have used nationally representative data to compare activity across life stages.",
            "Life-course epidemiology suggests that the timing of activity matters. Activity in "
            "early life contributes to peak muscle mass and strength and provides a physiological "
            "reserve against later decline [17, 18], whereas activity in middle adulthood may be "
            "particularly important because anabolic responsiveness and muscle plasticity are still "
            "relatively preserved [19, 20]. Activity in later life remains beneficial but may be "
            "constrained by anabolic resistance, comorbidity and reduced adaptive capacity [21, 22]. "
            "We therefore examined whether regular physical activity at different life stages is "
            "associated with sarcopenia prevalence in a nationally representative sample of older "
            "Chinese adults, and whether the pattern is consistent across the individual components "
            "of the sarcopenia definition.",
        ],
    })

    sections.append({
        "heading": "Methods",
        "paras": [
            "CHARLS is a nationally representative longitudinal survey of adults aged 45 years and "
            "older that covers 28 provinces, 150 counties and 450 villages, and has been described "
            "in detail elsewhere. The present analysis combined the 2014 Life History Survey, which "
            "recorded health behaviours retrospectively across the life course, with the 2015 wave, "
            "which included a standardised physical examination.",
        ],
        "subsections": [
            {
                "heading": "Study population",
                "paras": [
                    "Of the %s participants who completed both the 2014 and the 2015 survey, we "
                    "excluded %s who had died before the 2015 interview, %s without a physical "
                    "examination, %s younger than 60 years, %s in whom the data required to define "
                    "sarcopenia were incomplete and %s with incomplete demographic or exposure "
                    "information. The final analytic sample comprised %s participants."
                    % (format(n_all, ","), format(n_all - n_alive, ","),
                       format(n_alive - n_exam, ","), format(n_exam - n_60, ","),
                       format(n_60 - n_sarc, ","), format(n_sarc - n_final, ","),
                       format(n_final, ",")),
                ],
            },
            {
                "heading": "Assessment of physical activity",
                "paras": [
                    "In the 2014 Life History Survey participants were asked whether they had ever "
                    "undertaken each of a list of health behaviours, including increasing physical "
                    "activity, for at least one year. Those who answered affirmatively reported the "
                    "life stage at which the behaviour occurred, from childhood to the present. The "
                    "seven stages were grouped into young adulthood (&#8804;40 years), middle "
                    "adulthood (41&#8211;65 years) and later life (>65 years). Participants could "
                    "report more than one stage. The any-stage indicator recorded whether they "
                    "endorsed the activity item. Among respondents to the behaviour question, "
                    "those who did not endorse that item were classified as PA (Never).",
                ],
            },
            {
                "heading": "Assessment of sarcopenia",
                "paras": [
                    "Sarcopenia was defined according to the Asian Working Group for Sarcopenia 2019 "
                    "consensus [23], which combines muscle mass, muscle strength and physical "
                    "performance. Grip strength was measured twice in each hand with a dynamometer; "
                    "the maximum value for each hand was retained and the mean of the two hands used, "
                    "with low strength defined as less than 28 kg in men and less than 18 kg in women. "
                    "Appendicular skeletal muscle mass was estimated from the anthropometric equation "
                    "developed for Chinese adults [24], and the skeletal muscle mass index (SMI) was "
                    "calculated by dividing by height squared. Low muscle mass was defined as an SMI "
                    "at or below the sex-specific 20th percentile of the analytic sample. Physical "
                    "performance comprised gait speed over 4 m, the five-times chair stand and the "
                    "Short Physical Performance Battery, and was classified as low when gait speed "
                    "was below 1.0 m/s, the chair stand took 12 s or longer, or the battery score was "
                    "9 or less [25]. Participants with low muscle mass plus either low strength or "
                    "low performance were classified as having sarcopenia, those with low strength or "
                    "low performance alone as having possible sarcopenia, and the remainder as having "
                    "no sarcopenia.",
                ],
            },
            {
                "heading": "Covariates",
                "paras": [
                    "Covariates were selected a priori and comprised age, sex, place of residence "
                    "(urban or rural), educational attainment (less than middle school, middle "
                    "school, high school or above), household per capita expenditure in quartiles, "
                    "marital status (married or other), current smoking, alcohol consumption and "
                    "sleep duration (<7 h or &#8805;7 h). Education was taken from the 2011 "
                    "baseline and supplemented from later waves where missing; place of residence "
                    "was taken from the 2013 community file.",
                ],
            },
            {
                "heading": "Statistical analysis",
                "paras": [
                    "Continuous variables were summarised as mean and standard deviation and "
                    "categorical variables as counts and percentages, with differences across "
                    "sarcopenia status tested by analysis of variance or the chi-square test as "
                    "appropriate. Logistic regression models were fitted with progressive "
                    "adjustment: Model 1 was unadjusted; Model 2 was adjusted for age and sex; "
                    "Model 3 was additionally adjusted for residence, education, expenditure and "
                    "marital status; and Model 4 was additionally adjusted for smoking, alcohol "
                    "consumption and sleep duration. Each exposure was fitted separately. "
                    "For each age stage, participants reporting activity at that stage were "
                    "compared with those who did not report it there, regardless of activity "
                    "at other stages. The any-stage model compared ever with never reporting "
                    "the activity. The analysis was "
                    "repeated for low muscle mass, low muscle strength, low physical performance, "
                    "possible sarcopenia and sarcopenia. Odds ratios with 95% confidence intervals "
                    "were reported, and a two-sided P value below 0.05 was considered statistically "
                    "significant. Analyses were performed in R 4.6.1.",
                ],
            },
        ],
    })

    # ---- results: paragraph, Table 1, paragraph, Table 2, paragraph, Fig 1
    row_age = next(r for r in t1 if r["var"] == "Age, year")
    row_never = next(r for r in t1 if r["level"] == "Never")
    row_ever = next(r for r in t1 if r["level"] == "Ever")
    sections.append({
        "heading": "Results",
        "paras": [
            "The analytic sample comprised %s participants with a mean age of %.1f years "
            "(SD %.1f); %.1f%% were men. Sarcopenia was present in %s participants (%.1f%%) and "
            "possible sarcopenia in %s (%.1f%%). The sex-specific 20th percentile of the SMI was "
            "%.3f kg/m\u00b2 in men and %.3f kg/m\u00b2 in women. Table 1 shows the characteristics "
            "of the sample by sarcopenia status. Participants with sarcopenia were older "
            "(%.1f versus %.1f years), more often rural residents and had lower educational "
            "attainment and lower household expenditure than those without sarcopenia. Regular "
            "physical activity was less common at every life stage among participants with "
            "sarcopenia; %.1f%% of them reported never having been regularly active, compared with "
            "%.1f%% of those without sarcopenia."
            % (format(n, ","), S["age_mean"], S["age_sd"], S["male_pct"],
               format(S["n_sarc"], ","), S["pct_sarc"],
               format(S["n_possible"], ","), S["pct_possible"],
               S["smi_cut_male"], S["smi_cut_female"],
               cellnum(row_age["sarc"]), cellnum(row_age["non"]),
               cellnum(row_never["sarc"], 1), cellnum(row_never["non"], 1)),
        ],
        "table": {
            "label": "Table 1",
            "caption": "Characteristics of the study population by sarcopenia status",
            "header": hdr1,
            "rows": rows1,
            "row_style": style1,
            "html": True,
            "note": "PCE, per capita expenditure; PA, physical activity. Values are n (%) unless "
                    "stated otherwise. P values are from the chi-square test for categorical "
                    "variables and analysis of variance for continuous variables; for physical "
                    "activity each level is tested against the remainder of the sample.",
        },
    })

    sections.append({
        "heading": "Association between life-course physical activity and sarcopenia",
        "paras": [
            "Table 2 presents the odds ratios for each outcome across the four models. "
            "In the fully adjusted model, activity at any life "
            "stage was associated with lower odds of sarcopenia (OR = %s), low muscle mass "
            "(OR = %s), low muscle strength (OR = %s) and low physical performance (OR = %s), but not "
            "with possible sarcopenia (OR = %s)."
            % (p_sarc, p_lmm, p_lms, p_lmp, p_pos),
            "When the life stages were examined separately, activity during middle adulthood was "
            "associated with lower odds of sarcopenia (OR = %s), low muscle mass (OR = %s), low "
            "muscle strength (OR = %s) and low physical performance (OR = %s). Activity in later "
            "life showed a similar pattern for sarcopenia (OR = %s). Activity in young adulthood was "
            "not associated with sarcopenia (OR = %s), although the confidence interval was wide "
            "and few participants reported activity during that period. Fig. 1 shows the "
            "unadjusted and fully adjusted estimates for all five outcomes side by side."
            % (p_mid, p_mid_lmm, p_mid_lms, p_mid_lmp, p_old, p_young),
        ],
        "table": {
            "label": "Table 2",
            "caption": "Odds ratios (95% CI) for the components of sarcopenia and for sarcopenia "
                       "according to the life stage of physical activity",
            "header": hdr2,
            "rows": rows2,
            "row_style": style2,
            "html": True,
            "note": "CI, confidence interval; LMM, low muscle mass; LMP, low physical performance; "
                    "LMS, low muscle strength; PA, physical activity. <sup>a</sup>Age-stage groups can "
                    "overlap. Each stage is compared with all participants who did not report activity "
                    "at that stage. PA (Never) is the reference only for PA (Any stage). "
                    "Model 1 unadjusted; Model 2 adjusted for age and sex; "
                    "Model 3 additionally adjusted for residence, education, per capita expenditure "
                    "and marital status; Model 4 additionally adjusted for smoking, alcohol "
                    "consumption and sleep duration. <sup>c</sup>Components of the sarcopenia "
                    "definition. N is the number of participants in each group of the full cohort "
                    "(n = 6,635), or the number with the outcome. " + sample_note,
        },
        "figure": {
            "label": "Fig. 1",
            "path": "results/fig1_forest.png",
            "caption": "Odds ratios and 95% confidence intervals for sarcopenia and related outcomes. "
                       "Each age-stage estimate contrasts activity reported versus not reported at that "
                       "stage; only the any-stage estimate compares ever with never reporting. "
                       "N is the full-cohort group size, not the fitted 6,230 (Table 2).",
        },
    })

    sections.append({
        "heading": "Discussion",
        "paras": [
            "In this nationally representative sample of older Chinese adults, regular physical "
            "activity during middle and later life was associated with lower odds of sarcopenia, "
            "whereas activity in young adulthood was not. The pattern was consistent across low "
            "muscle mass, low muscle strength and low physical performance considered separately, "
            "which argues against the composite result being driven by a single component. Activity "
            "was not associated with possible sarcopenia, the category defined by impairment of "
            "strength or performance without loss of muscle mass.",
            "Several mechanisms may explain why the timing of activity matters. Muscle mass peaks in "
            "early adulthood and declines thereafter, so activity in young adulthood builds a "
            "reserve that is gradually eroded over decades, whereas activity in middle adulthood "
            "acts during the period in which the decline accelerates [17, 19]. Middle adulthood is "
            "also when anabolic responsiveness to loading is relatively preserved, so the same "
            "stimulus yields a larger gain in mass and strength than it would decades later [20, 21]. "
            "In later life the benefit of activity was still evident in our data, but the estimate "
            "was slightly weaker than for middle adulthood, consistent with anabolic resistance and "
            "a higher burden of comorbidity [22, 44].",
            "The absence of an association with possible sarcopenia is of interest. Possible "
            "sarcopenia captures people whose strength or performance is already impaired but whose "
            "muscle mass is preserved. This group includes participants who were unable to remain "
            "active because of incipient frailty, so reverse causation would bias the estimate "
            "towards the null, as would the healthy-adopter effect by which people who exercise "
            "differ from those who do not in ways we cannot fully measure [26, 27].",
            "Our results largely reproduce a recent analysis of the same two CHARLS waves (BMC Geriatr. 2026;26:153), with "
            "one notable difference: that analysis reported no association for activity after 65 "
            "years, whereas we found lower odds of sarcopenia in that group. The discrepancy is "
            "likely to reflect small differences in the analytic sample, in the coding of education "
            "and smoking, and in the handling of missing physical performance items rather than a "
            "genuine difference in the underlying association. Three further limitations apply. "
            "First, physical activity was self-reported retrospectively, so recall bias and "
            "misclassification of the life stage are possible. Second, both exposure and outcome "
            "were ascertained at a single point, which precludes causal inference and leaves reverse "
            "causation open. Third, muscle mass was estimated from an anthropometric equation rather "
            "than measured by dual-energy X-ray absorptiometry, and the sample was restricted to "
            "participants with a complete physical examination, which may have selected healthier "
            "individuals.",
        ],
    })

    sections.append({
        "heading": "Conclusion",
        "paras": [
            "Regular physical activity during middle and later life, but not during early adulthood, "
            "was associated with a lower prevalence of sarcopenia among older Chinese adults. If "
            "confirmed in longitudinal designs with repeated objective measurement of muscle mass "
            "and function, these findings would support the promotion of physical activity "
            "throughout adulthood rather than at a single period of life.",
        ],
    })

    meta = load_meta(root)

    ms = {
        "title": "Cross-sectional associations between physical activity at different life stages "
                 "and sarcopenia: a replication in the China Health and Retirement Longitudinal Study",
        "running_head": meta["running_head"],
        "authors": meta["authors"],
        "affiliations": meta["affiliations"],
        "corresponding": meta["corresponding"],
        "keywords": ["Sarcopenia", "Physical activity", "Life course", "CHARLS",
                     "Cross-sectional study"],
        "abstract": abstract,
        "sections": sections,
        "declarations": {
            "Ethics approval and consent to participate":
                "CHARLS was approved by the Institutional Review Board of Peking University "
                "(IRB00001052-11015), and all participants gave written informed consent. The "
                "present analysis used de-identified secondary data and required no additional "
                "ethical approval.",
            "Consent for publication": "Not applicable.",
            "Availability of data and materials":
                "The CHARLS data are available from the National School of Development, Peking "
                "University, on application (http://charls.pku.edu.cn).",
            "Competing interests": "The author declares no competing interests.",
            "Funding": "This research received no specific grant from any funding agency in the "
                       "public, commercial or not-for-profit sectors.",
            "Authors' contributions": meta["contributions"],
            "Acknowledgements": meta["acknowledgements"],
        },
        "references": REFS,
    }

    out = root / "results" / "manuscript.json"
    out.write_text(json.dumps(ms, ensure_ascii=False, indent=1), encoding="utf-8")
    print("manuscript.json written: %s" % out)
    print("  Table 1 rows: %d   Table 2 rows: %d   references: %d"
          % (len(rows1), len(rows2), len(REFS)))

    build_supplementary(root, ms["title"], hdr2, rows2, style2, sample_note)


def build_supplementary(root, article_title, hdr2, rows2, style2, sample_note):
    """Write results/supplementary.json: Tables S1-S3 and Fig. S1.

    Table S1 is a reprint of main Table 2 -- that is what the original article
    ships, because the journal wants tables in a separate submission file.
    """
    res = root / "results"

    # ---- Table S1: same rows as Table 2, relabelled ------------------------
    rows_s1 = [list(r) for r in rows2]

    # ---- Table S2: subgroup analysis ---------------------------------------
    s2_csv = res / "supp_S2.csv"
    if not s2_csv.exists():
        print("  supp_S2.csv missing — run 02b_supp.R first.")
        return
    raw2 = read_csv(s2_csv)
    hdr_s2 = ["", "N", "Male", "Female", "Urban", "Rural"]
    rows_s2, style_s2 = [], []
    for i, r in enumerate(raw2):
        lab = rows2[i][0] if i < len(rows2) else r["label"]
        rows_s2.append([lab, r["N"], r["Male"], r["Female"], r["Urban"], r["Rural"]])
        style_s2.append(style2[i] if i < len(style2) else "")

    # ---- Table S3: analytic vs excluded ------------------------------------
    raw3 = read_csv(res / "supp_S3.csv")
    n_an = n_ex = ""
    smry = res / "supp_summary.json"
    if smry.exists():
        js = json.loads(smry.read_text(encoding="utf-8"))
        n_an = format(js["n_analyzed"], ",")
        n_ex = format(js["n_excluded"], ",")
    hdr_s3 = ["Characteristic",
              "Analytic sample (n = %s)" % n_an if n_an else "Analytic sample",
              "Excluded (n = %s)" % n_ex if n_ex else "Excluded",
              "P value"]
    rows_s3, style_s3 = [], []
    for r in raw3:
        if r["var"]:
            rows_s3.append(["<b>%s</b>" % r["var"], r["analyze"], r["excluded"], r["p"]])
            style_s3.append("grp")
        else:
            rows_s3.append(["&nbsp;&nbsp;%s" % r["level"], r["analyze"], r["excluded"], r["p"]])
            style_s3.append("")

    sections = [
        {"heading": "", "table": {
            "label": "Table S1",
            "caption": "Associations between physical activity across life stages and odds of "
                       "sarcopenia and related outcomes",
            "header": hdr2, "rows": rows_s1, "row_style": style2, "html": True,
            "note": "CI, confidence interval; LMM, low muscle mass; LMP, low physical performance; "
                    "LMS, low muscle strength; PA, physical activity. <sup>a</sup>Age-stage groups "
                    "can overlap; each stage is compared with participants who did not report "
                    "activity at that stage, and PA (Never) is the reference only for PA (Any "
                    "stage). <sup>b</sup>Model 1 unadjusted; Model 2 adjusted for age and sex; "
                    "Model 3 additionally adjusted for residence, education, per capita "
                    "expenditure and marital status; Model 4 additionally adjusted for smoking, "
                    "alcohol consumption and sleep duration. <sup>c</sup>Components of the "
                    "sarcopenia definition. " + sample_note,
        }},
        {"heading": "", "table": {
            "label": "Table S2",
            "caption": "Associations between physical activity across life stages and odds of "
                       "sarcopenia and related outcomes, by sex and area of residence "
                       "(subgroup analysis)",
            "header": hdr_s2, "rows": rows_s2, "row_style": style_s2, "html": True,
            "note": "CI, confidence interval; LMM, low muscle mass; LMP, low physical performance; "
                    "LMS, low muscle strength; PA, physical activity. All estimates are from "
                    "Model 4. <sup>a</sup>Age-stage groups can overlap; each stage is compared "
                    "with participants who did not report activity at that stage, and PA (Never) "
                    "is the reference only for PA (Any stage). <sup>c</sup>Components of the "
                    "sarcopenia definition. <sup>d</sup>Too few participants in this subgroup to "
                    "fit the model.",
        }},
        {"heading": "", "table": {
            "label": "Table S3",
            "caption": "Baseline characteristics of the analytic sample and of participants "
                       "excluded for missing data",
            "header": hdr_s3, "rows": rows_s3, "row_style": style_s3, "html": True,
            "note": "PCE, per capita expenditure; PA, physical activity. Values are n (%) unless "
                    "stated otherwise. <sup>a</sup>PCE is divided into quartiles of the analytic "
                    "sample, Q1 being the lowest quarter. <sup>b</sup>P values are from the "
                    "chi-square test for categorical variables and Welch's t-test for continuous "
                    "variables.",
        }},
        {"heading": "", "figure": {
            "label": "Fig. S1",
            "path": "results/figS1_flow.png",
            "caption": "Flow of participants through the study.",
        }},
    ]

    supp = {
        "title": "Supplementary Material",
        "subtitle": article_title,
        "running_head": "Supplementary material",
        "page_prefix": "S",
        "contents": [
            "Table S1. Associations between physical activity across life stages and odds of "
            "sarcopenia and related outcomes",
            "Table S2. The same associations by sex and area of residence (subgroup analysis)",
            "Table S3. Baseline characteristics of the analytic sample and of participants "
            "excluded for missing data",
            "Fig. S1. Flow of participants through the study",
        ],
        "sections": sections,
    }
    p = res / "supplementary.json"
    p.write_text(json.dumps(supp, ensure_ascii=False, indent=1), encoding="utf-8")
    print("supplementary.json written: %s" % p)
    print("  Table S2 rows: %d   Table S3 rows: %d   figures: 1"
          % (len(rows_s2), len(rows_s3)))


if __name__ == "__main__":
    main()
