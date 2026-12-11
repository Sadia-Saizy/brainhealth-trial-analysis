# Statistical Analysis Plan

**Study:** BRAIN-LIFE (simulated) — a 2-year, 5-site randomized trial of a Structured vs. Self-Guided multidomain lifestyle intervention for cognitive health in older adults at risk for cognitive decline
**Version:** 1.0 (finalized before unblinding)  **Author:** Sadia Saizy, MPH
**Note:** All data are simulated for training and portfolio purposes. The design is loosely modeled on the public description of U.S. POINTER. No real participant data are used.

---

## 1. Study design

| Item | Specification |
|---|---|
| Design | Parallel-group, two-arm randomized trial, 1:1 allocation |
| Randomization | Permuted blocks of 4, stratified by site |
| Sites | 5 (A–E), each exporting data in its own format |
| Population | Adults 60–79, sedentary, with cardiometabolic risk factors |
| Arms | **STRUCT**: structured, facilitated multidomain lifestyle program; **SG**: self-guided program with educational materials |
| Follow-up | Visits at months 0, 6, 12, 18, 24 (window ±45 days) |
| Planned N | 1,200 (600 per arm) |

## 2. Objectives and endpoints

| Objective | Endpoint | Primary analysis |
|---|---|---|
| **Primary:** Compare 2-year rate of change in global cognition | Global cognitive composite (mean of four baseline-standardized z-scores), all visits | Linear mixed-effects model (§6.1) |
| Secondary 1: Time to clinical progression | Adjudicated incident MCI or dementia | Cox proportional hazards (§6.3) |
| Secondary 2: Domain-specific change | Memory, executive function (Trails B), processing speed (DSST), language (category fluency) z-scores | Same model as primary, per domain, with Holm adjustment |
| Mechanistic: Pathway through physical activity | 12-month change in moderate-to-vigorous physical activity (MVPA, min/week) | Causal mediation analysis (§6.4) |
| Safety | Adverse events (AEs), serious AEs (SAEs) | Descriptive, by arm (§7) |

### 2.1 Derivation of the composite
1. Trails B is log-transformed and sign-reversed so that higher = better for every test.
2. Each test is standardized with the **pooled baseline mean and SD** (both arms, all sites): `z = (x − mean₀) / sd₀`.
3. The global composite is the mean of the available z-scores, requiring **at least 3 of 4** tests; otherwise it is set to missing.
4. Because the baseline SDs are fixed, change over time is in baseline-SD units.

## 3. Sample size and power

**Primary endpoint.** Planning assumptions (from prior lifestyle-intervention trials and pilot data):
- SD of individual 2-year composite slopes ≈ 0.24 SD/year (two-stage approximation, conservative compared with the mixed model)
- Minimum clinically important difference in slope (MCID): **0.045 SD/year** (≈0.09 SD at 24 months)
- Two-sided α = 0.05; anticipated attrition 15% by month 24

With 510 evaluable participants per arm (600 randomized − 15%), power ≈ **85%** to detect the MCID. The power for smaller effects is reported for transparency:

| True slope difference (SD/yr) | Power (510/arm) |
|---|---|
| 0.030 | 51% |
| 0.035 | 64% |
| 0.040 | 76% |
| 0.045 | 85% |

Program: `sas/04_power.sas` (PROC POWER, plus a simulation-based power check for the mixed model).

**Simulation check of the planned mixed model** (500 replicates per scenario; 600 randomized per arm; intercept SD 0.82, slope SD 0.08, residual SD 0.30, 4% dropout per follow-up visit):

| True slope difference | Power | Mean estimate | Empirical SE | Mean model SE |
|---|---|---|---|---|
| 0.045 (MCID) | 94.8% | 0.0457 | 0.0129 | 0.0127 |
| 0.035 | 77.4% | 0.0351 | 0.0138 | 0.0127 |

Because the mixed model uses all visits, it has more power than the conservative two-stage calculation (94.8% vs 85% at the MCID). The estimates are unbiased, and the model-based standard errors match the empirical ones, so the Kenward-Roger inference is well calibrated. With 500 replicates, the Monte Carlo SE of each power estimate is about 1–2 percentage points.

**Secondary time-to-event endpoint.** Detecting HR = 0.75 with 80% power (Schoenfeld) requires ~380 events. About 100–120 events are expected in 2 years, so this endpoint is **not powered for confirmatory inference**; it is reported with estimates and 95% CIs.

## 4. Analysis populations
- **Intention-to-treat (ITT):** all randomized participants, analyzed by assigned arm. Primary population.
- **Modified ITT (mITT):** ITT participants with a baseline and ≥1 follow-up composite. Used for the two-stage sensitivity analysis.
- **Per-protocol (PP):** mITT participants who completed the month-24 visit within window. Sensitivity only.

## 5. Data management and quality control
Data from five sites are harmonized to a common data model following `docs/harmonization_spec.md`. QC checks before analysis (program `sas/02_qc.sas`):
- Range and plausibility checks (e.g., SBP 60–250 mmHg; Trails B 15–300 s)
- Exact and conflicting duplicate records (same participant and visit)
- Visit-window deviations (actual vs. scheduled date, ±45 days)
- Orphan records (visits without a baseline record)
- Missing-data codes (e.g., −999) converted to missing
- Cross-site consistency (distributions by site)

Values failing range checks are set to missing (not imputed) and listed in a QC log with participant, visit, variable, original value, and rule. Conflicting duplicates keep the first-entered record, and all conflicts are queried. Out-of-window visits are kept for ITT and flagged for the PP analysis.

## 6. Statistical methods

### 6.1 Primary analysis — linear mixed-effects model
Composite score Y for participant *i* at time *t* (years since randomization, using the actual visit date):

```
Y_it = β0 + β1·t + β2·STRUCT_i + β3·(STRUCT_i × t) + Σγ·Site_i + δ·covariates_i
       + b0i + b1i·t + ε_it
```
- Random intercept and random slope (b0i, b1i) with unstructured covariance; ε_it ~ N(0, σ²)
- Fixed adjustment for site (stratification factor) and the pre-specified prognostic covariates age, sex, education, and APOE ε4
- **Estimand:** β3, the difference in annual rate of change (STRUCT − SG), under a treatment-policy strategy for intercurrent events
- Estimation: REML; Kenward-Roger denominator degrees of freedom
- Reported: β3 with 95% CI and p-value; model-based mean change at 24 months by arm and the between-arm difference
- Missing data: valid under missing at random (MAR) given observed outcomes and covariates

Program: `sas/06_primary_mixed.sas` (PROC MIXED); R mirror `R/analysis_mirror.R` (lme4/lmerTest).

### 6.2 Sensitivity and supplementary analyses (`sas/07_sensitivity.sas`)
1. **Time as categorical visit** (mixed model for repeated measures, MMRM) with unstructured covariance — treatment difference at month 24.
2. **Unadjusted** model (site only).
3. **Per-protocol** population.
4. **Two-stage** analysis: per-person OLS slopes, compared by ANCOVA.
5. **Missing not at random (MNAR) tipping-point / delta adjustment:** multiple imputation (PROC MI, m = 50) with month-24 imputed values in STRUCT shifted by δ ∈ {0, −0.05, −0.10, −0.15, −0.20} SD, to find the δ at which significance is lost.
6. **Pre-specified effect modification:** arm × time × modifier for APOE ε4, sex, age (<70 vs ≥70), and baseline hypertension. Interaction p-values are reported descriptively; no subgroup claims are made without a significant interaction.

### 6.3 Secondary — time to incident MCI/dementia (`sas/08_survival.sas`)
- Time origin: randomization. Events: adjudicated MCI or dementia. Censoring: last contact.
- Kaplan–Meier curves by arm and log-rank test, stratified by site
- Cox model stratified by site, adjusted for age, sex, education, APOE ε4: HR (95% CI)
- PH assumption: Schoenfeld residuals, plus a time-dependent interaction `arm × log(t)`

### 6.4 Mechanistic — mediation through physical activity (`sas/09_mediation.sas`)
- Exposure: arm (STRUCT vs SG). Mediator: 12-month change in MVPA (min/week). Outcome: individual composite slope (empirical Bayes or OLS) or the 24-month composite change.
- Counterfactual framework: natural direct effect (NDE), natural indirect effect (NIE), total effect (TE), and proportion mediated, with bootstrap 95% CIs (1,000 replicates).
- Confounders of the mediator–outcome relationship: age, sex, education, APOE ε4, baseline MVPA, site.
- **Assumptions (stated in report):** no unmeasured mediator–outcome confounding, no exposure-induced mediator–outcome confounding. Randomization protects only the exposure–mediator and exposure–outcome paths.
- Program: PROC CAUSALMED; R mirror with the `mediation` package.

### 6.5 Multiplicity
One primary endpoint is tested at α = 0.05. The four domain endpoints are adjusted with the Holm procedure. All other analyses are supportive or exploratory and reported with 95% CIs.

## 7. Safety and DSMB reporting (`sas/10_dsmb_report.sas`)
- Open report (pooled): enrollment by site and month, retention and visit completion, data completeness and QC metrics
- Closed report (by arm): AE and SAE counts, participants with ≥1 AE/SAE, AE rate per 100 person-years by type, and related AEs
- Output: RTF tables produced with ODS

## 8. Software
SAS 9.4 (primary); R 4.x (independent replication of the primary, survival, and mediation models); Python 3 (data simulation only).

## 9. Deviations from this plan
Any deviation is documented in `docs/analysis_log.md` with date and rationale.
