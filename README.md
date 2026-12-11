# BRAIN-LIFE: Statistical Analysis of a Simulated Multisite Lifestyle-Intervention Trial for Cognitive Aging

An end-to-end biostatistics project. It takes a simulated **2-year, 5-site randomized clinical trial** of a structured vs. self-guided multidomain lifestyle intervention in older adults at risk for cognitive decline from study design to the final statistical report. The design is loosely modeled on the publicly described U.S. POINTER trial.

> **All data are simulated.** No real participant data are used, approximated, or derived. The simulation's true parameters are published in `data/validation/true_parameters.json`, so every estimate can be checked against a known answer.

**Author:** Sadia Saizy, MPH · SAS Certified Associate (SAS 9.4) · [LinkedIn](https://www.linkedin.com/in/sadia-saizy-391264150)

> **How this project was built:** developed with AI assistance as a structured learning project. The author ran every program in SAS, debugged the issues (see [`docs/analysis_log.md`](docs/analysis_log.md)), validated the results against the known true values, and wrote the interpretation.

---

## What the project covers

| Stage | What is done | Where |
|---|---|---|
| **Study design** | Statistical analysis plan: estimand, primary/secondary endpoints, populations, sensitivity analyses, multiplicity | `docs/SAP.md` |
| **Sample size & power** | Analytic power (PROC POWER), simulation-based power for the planned mixed model, events needed for the time-to-event endpoint | `sas/04_power.sas` |
| **Multisite data harmonization** | Five site exports with different variable names, codings, units, date formats, missing-value codes, and wide vs. long layouts, mapped to one common data model | `docs/harmonization_spec.md`, `sas/01_import_harmonize.sas` |
| **Data quality control** | Exact and conflicting duplicates, range checks, visit-window deviations, orphan records, cross-site distribution checks, QC log | `sas/02_qc.sas` |
| **Derivations** | Baseline-standardized cognitive z-scores, global composite, analysis populations (ITT / mITT / per-protocol) | `sas/03_derive.sas` |
| **Table 1** | Baseline characteristics by arm (RTF) | `sas/05_table1.sas` |
| **Primary analysis** | Linear mixed model with random intercept and slope (PROC MIXED, Kenward-Roger); domain outcomes with Holm adjustment | `sas/06_primary_mixed.sas` |
| **Sensitivity analyses** | MMRM, unadjusted, per-protocol, two-stage, **MNAR tipping-point multiple imputation**, effect modification (APOE ε4, sex, age, hypertension) | `sas/07_sensitivity.sas` |
| **Survival analysis** | Kaplan-Meier, stratified log-rank, Cox PH stratified by site, PH diagnostics | `sas/08_survival.sas` |
| **Mediation analysis** | Counterfactual NDE/NIE through change in physical activity (PROC CAUSALMED, bootstrap) with product-of-coefficients cross-check | `sas/09_mediation.sas` |
| **DSMB report** | Open (pooled) and closed (by-arm) safety report: enrollment, retention, data quality, AE/SAE rates per 100 person-years | `sas/10_dsmb_report.sas` |
| **Independent replication** | Primary, Cox, and mediation models re-fit in R | `R/analysis_mirror.R` |
| **Validation** | Expected QC counts from an independent Python re-implementation; estimates compared with the true simulation parameters | `validation/`, `data/validation/` |

## Study design (simulated)

- **Participants:** 1,200 adults aged 60–79 with cardiometabolic risk, randomized 1:1 within site (permuted blocks of 4)
- **Arms:** Structured (STRUCT) vs. Self-guided (SG) multidomain lifestyle intervention
- **Visits:** months 0, 6, 12, 18, 24
- **Cognition:** word-list recall (memory), Trails B (executive function), DSST (processing speed), category fluency (language), combined into a global composite
- **Other measures:** systolic BP, MVPA minutes/week, fasting glucose, weight (months 0, 12, 24); adjudicated incident MCI/dementia; adverse events
- **Built-in realism:** informative (MAR) dropout, missed visits, site-specific data-entry problems

## Key results

| Analysis | Estimate (95% CI) | True value |
|---|---|---|
| **Primary: difference in annual cognitive slope** (STRUCT − SG) | **0.035 SD/yr (0.008, 0.061), p = 0.011** | 0.034 |
| Difference in change at 24 months | 0.069 SD (0.016, 0.122) | 0.068 |
| MMRM difference at 24 months (no linearity assumption) | 0.061 SD (0.005, 0.118) | 0.068 |
| Incident MCI/dementia, Cox HR | 0.72 (0.49, 1.05), p = 0.091 | 0.75 |
| Natural indirect effect via physical activity | 0.0068 (−0.004, 0.018); 18% mediated | 0.0078; 23% |

Every key estimate recovers its true value within its 95% CI. The full write-up, including the sensitivity analyses, the tipping-point caveat, and safety, is in [`docs/statistical_report.md`](docs/statistical_report.md). Figures and Table 1 are in [`results/`](results/).

![Observed change in global cognition by arm](results/Figure1_cognitive_change.png)

## True values to recover (composite scale)

| Quantity | True value |
|---|---|
| Annual composite slope, SG arm | 0.059 SD/yr |
| Difference in annual slope, STRUCT − SG (**primary estimand**) | 0.034 SD/yr |
| Difference at 24 months | 0.068 SD |
| Hazard ratio, incident MCI/dementia | 0.75 |
| Natural indirect effect via physical activity | 0.0078 SD/yr (≈23% mediated) |

The true primary effect (0.034) is smaller than the effect the trial was powered for (MCID 0.045, ~85% power). This was deliberate: it shows why an SAP reports the power for smaller effects and why a well-specified analysis matters.

Expected QC findings (`data/validation/expected_qc_counts.json`): 12 exact duplicate rows, 5 conflicting duplicate visits, 10 values failing range checks, 4 out-of-window visits, 6 missing baseline covariates, and **5,482 clean visit records**.

## How to run

### SAS (primary)
1. Upload the repository folder to SAS OnDemand for Academics (free for learners) or any SAS 9.4 / Viya installation.
2. In `sas/00_setup.sas`, set `%let root = ...` to the folder path. Set the same path in `sas/99_run_all.sas`.
3. Submit `sas/99_run_all.sas`. Outputs (HTML and RTF reports, figures) go to `output/`, and analysis datasets go to `data/derived/`.
   - `04_power.sas` and `07_sensitivity.sas` take the longest (simulation and multiple imputation). To test quickly, lower `nsim` and `nimpute`.
   - `09_mediation.sas` requires PROC CAUSALMED (SAS/STAT 15.1 or later).

### R replication
```bash
Rscript R/analysis_mirror.R   # after the SAS run creates data/derived/*.csv
```

### Regenerate the data (optional)
```bash
python simulation/simulate_trial.py            # seed 20 (default)
SIM_SEED=7 python simulation/simulate_trial.py # another trial realization
python validation/expected_qc_counts.py        # recompute expected QC counts
```

## Repository structure
```
├── docs/
│   ├── SAP.md                    # statistical analysis plan
│   ├── harmonization_spec.md     # site-to-CDM mapping, plausibility ranges
│   ├── statistical_report.md     # results write-up (fill in after running)
│   └── analysis_log.md           # dated decisions and deviations
├── simulation/simulate_trial.py  # data-generating process (Python)
├── data/
│   ├── raw/                      # 5 site exports (20 CSV files)
│   ├── validation/               # true parameters, expected QC counts
│   └── derived/                  # created by SAS
├── sas/                          # 00-10 analysis programs + 99_run_all.sas
├── R/analysis_mirror.R           # independent replication
├── validation/expected_qc_counts.py
├── output/                       # working outputs regenerated by SAS (git-ignored)
└── results/                      # final tables, figures and report for readers
```

## Methods references
- Laird NM, Ware JH. Random-effects models for longitudinal data. *Biometrics.* 1982;38:963–974.
- Kenward MG, Roger JH. Small sample inference for fixed effects from restricted maximum likelihood. *Biometrics.* 1997;53:983–997.
- Ratitch B, O'Kelly M, Tosiello R. Missing data in clinical trials: from clinical assumptions to statistical analysis using pattern mixture models. *Pharm Stat.* 2013;12:337–347.
- VanderWeele TJ. *Explanation in Causal Inference: Methods for Mediation and Interaction.* Oxford University Press; 2015.
- Schoenfeld DA. Sample-size formula for the proportional-hazards regression model. *Biometrics.* 1983;39:499–503.
- ICH E9(R1) Addendum on estimands and sensitivity analysis in clinical trials. 2019.
