# Statistical Report — BRAIN-LIFE (simulated)


**Prepared by:** Sadia Saizy, MPH  **Date:** December 10, 2026  **SAP version:** 1.0

---

## 1. Summary
In this simulated two-year, five-site randomized trial (N = 1,200), global cognition improved faster with the structured multidomain lifestyle intervention than with the self-guided intervention. The difference in annual slope was 0.035 SD/year (95% CI 0.008–0.061; p = 0.011), or 0.069 SD at 24 months. The slope result was consistent across unadjusted, per-protocol, two-stage, and MMRM analyses. A tipping-point analysis showed that significance at the single 24-month time point depended on the missing-at-random assumption. The hazard of incident MCI/dementia was lower in the structured arm (HR 0.72, 95% CI 0.49–1.05; p = 0.091); this secondary endpoint was not powered for confirmatory testing. About 18% of the cognitive effect was estimated to operate through increased physical activity (CI includes zero), under the no-unmeasured-confounding assumption for the mediator–outcome path. Adverse events were more frequent in the structured arm, mostly non-serious musculoskeletal pain and falls, with no increase in serious AEs. All key estimates recovered the simulation's true values within their 95% CIs.

## 2. Data management and quality
Source: `output/qc_report.html`

| QC check | Count | Action |
|---|---|---|
| Exact duplicate visit rows | 12 | Removed |
| Conflicting duplicates (pid-visit) | 5 | First record kept; queried with site D |
| Values failing range checks | 10 | Set to missing; queried |
| Visits outside ±45-day window | 4 | Kept (ITT); excluded from per-protocol |
| Missing baseline covariates | 6 | Site B; complete-case for adjusted models |
| Clean visit records | 5,482 | — |

*Validation:* all counts match the independent Python re-implementation (`data/validation/expected_qc_counts.json`).

## 3. Participants
Randomized: STRUCT 600, SG 600. Analysis populations: mITT 586 / 571; per-protocol (month-24 visit within window) 517 / 491. Baseline characteristics were balanced (Table 1, `results/Table1_BRAIN-LIFE.docx`).

## 4. Primary endpoint — global cognitive composite
Source: `output/primary_analysis.html`

| Estimate | Value (95% CI) | True value |
|---|---|---|
| Annual slope, SG | 0.053 (0.034, 0.072) | 0.059 |
| Annual slope, STRUCT | 0.088 (0.069, 0.106) | 0.093 |
| **Difference in annual slope** | **0.035 (0.008, 0.061); p = 0.011** | **0.034** |
| Difference in change at 24 months | 0.069 (0.016, 0.122); p = 0.011 | 0.068 |

Analysis set: 1,194 participants (6 excluded for missing education or APOE ε4), 5,456 visits. All 95% CIs contain the true simulation values.

Variance components are in `output/primary_analysis.html` (Covariance Parameter Estimates).

*Figure 1* (`results/Figure1_cognitive_change.png`): observed mean change from baseline by arm and visit. Both arms improve; the arms separate from month 12, and at month 24 observed change is 0.163 SD (STRUCT) vs 0.104 SD (SG). Observed means use participants still in follow-up at each visit. The mixed model instead uses all available data under MAR.

*Model diagnostics:* Conditional residuals (n = 5,456) showed no evidence of heteroscedasticity, nonlinearity, or departure from normality: residual-vs-predicted plot without pattern, symmetric histogram, linear Q-Q plot.
Interpretation: Both arms improved over two years, consistent with practice effects plus benefit from either lifestyle program. Global cognition improved faster with the structured intervention than with the self-guided intervention, by 0.035 SD/year (95% CI 0.008–0.061; p = 0.011), or about 0.07 SD over 24 months. Age, education, and APOE ε4 were associated with cognitive level; sex and site were not.

*Methods note:* the 24-month contrast is the difference in change from baseline (2 × slope difference). An earlier version also included the baseline arm difference, which randomization makes zero in expectation; including it widened the CI to (−0.031, 0.168) without changing the point estimate (see `analysis_log.md`).

### Secondary cognitive domains (Holm-adjusted)
| Domain | Slope difference (95% CI) | Holm p |
|---|---|---|
| Memory | 0.059 (0.013, 0.106) | 0.049 |
| Executive function | 0.024 (−0.017, 0.065) | 0.51 |
| Processing speed | 0.039 (−0.006, 0.084) | 0.26 |
| Language | 0.004 (−0.053, 0.062) | 0.88 |

All four point estimates favored the structured arm. After Holm adjustment, only memory reached significance. In the simulation the true effect was nearly identical across domains (about 0.03–0.04 SD/year), so the apparent differences between domains reflect sampling variability in single tests, not domain-specific effects. Every domain CI contains its true value. This supports using the composite as the primary endpoint.

## 5. Sensitivity analyses
Source: `output/sensitivity_analyses.html`

| Analysis | Estimate (95% CI) | p |
|---|---|---|
| Primary (adjusted LMM) | 0.0346 (0.0081, 0.0611) | 0.011 |
| Unadjusted (site only) | 0.0329 (0.0064, 0.0594) | 0.015 |
| Per-protocol | 0.0343 (0.0074, 0.0611) | 0.013 |
| Two-stage (individual slopes) | 0.0346 (0.0062, 0.0629) | 0.017 |
| MMRM, difference at month 24 | 0.061 (0.005, 0.118) | 0.034 |

The slope difference was stable across covariate adjustment, analysis population, and estimation approach (0.033–0.035 SD/year; all p < 0.02). The MMRM makes no linearity assumption, and its 24-month difference (0.061) agrees with the linear mixed model (0.069) and the true value (0.068), so the linear-trend assumption is reasonable. MMRM least-squares mean differences (STRUCT − SG) by visit were 0.001 (month 6), 0.051 (12), 0.048 (18), and 0.061 (24).

**Tipping point (24-month change, delta-adjusted MI, m = 50):**

| Shift in imputed STRUCT month-24 values (SD) | Difference (95% CI) | p |
|---|---|---|
| 0 (MAR) | 0.058 (0.001, 0.114) | 0.045 |
| −0.05 | 0.050 (−0.007, 0.106) | 0.083 |
| −0.10 | 0.040 (−0.016, 0.096) | 0.16 |
| −0.15 | 0.034 (−0.023, 0.090) | 0.24 |
| −0.20 | 0.025 (−0.034, 0.084) | 0.40 |

The single-timepoint 24-month analysis is already borderline under MAR (p = 0.045), and significance is lost at a shift of about −0.01 SD. That shift is very small: missing STRUCT participants would only need to score slightly worse at month 24 than MAR predicts. The slope-based primary analysis uses every visit and is more precise (p = 0.011). Still, this means confidence in the effect rests on the MAR assumption and on modeling the full trajectory. A tipping-point analysis applied directly to the slope estimand would be a useful extension. (In the simulation, dropout was MAR by design, so the delta = 0 row is the correct one; its CI contains the true 24-month effect of 0.068.)

**Effect modification:** No arm × time × modifier interaction approached significance (APOE ε4 p = 0.62; sex p = 0.70; age ≥ 70 p = 0.72; hypertension p = 0.83), consistent with the simulation, which had no true effect modification. Subgroup claims are not made.

## 6. Time to incident MCI/dementia
Source: `output/survival_analysis.html`
Analysis set: 1,183 participants with follow-up time > 0. Events: STRUCT 46/593, SG 61/590. Incidence per 100 person-years: 4.28 vs 6.04. Kaplan–Meier cumulative incidence in SG: 6.4% at 1 year, 11.4% at 2 years (median not reached in either arm).

Cox model stratified by site, adjusted for age, sex, education, APOE ε4: **HR 0.72 (95% CI 0.49–1.05; p = 0.091)**. Covariates: age HR 1.05 per year (1.01–1.10), APOE ε4 HR 1.73 (1.17–2.54); sex and education were not associated. True values: arm HR 0.75, age 1.06/year, APOE ε4 1.60, so all are recovered within their CIs.

Interpretation: the point estimate suggests about 28% lower hazard of incident MCI/dementia with the structured intervention, but the CI includes no effect. As anticipated in the SAP (~30% power with ~100 events for HR 0.75), this secondary endpoint was underpowered. The result is reported as an estimate, not as evidence of no effect.

PH assumption: the Schoenfeld residual LOESS curve for arm stayed within ±0.25 of zero with no consistent trend. The time-dependent term trt × log(time) was borderline (coefficient 0.50, p = 0.048), which taken alone would suggest a benefit that weakens over follow-up (implied HR about 0.56 at 6 months, 0.80 at 1 year, 1.13 at 2 years). With only 107 events, a single borderline test, and no clear trend in the residual plot, this is weak evidence of non-proportionality. The Cox HR is interpreted as an average hazard ratio over follow-up. A restricted mean survival time (RMST) comparison, which does not assume PH, would be the natural supplementary analysis. (In the simulation, hazards were proportional by construction, so this p = 0.048 is a false positive: about 1 in 20 such tests will cross 0.05 by chance.)

## 7. Mediation through physical activity
Source: `output/mediation_analysis.html`

| Effect | Estimate (95% bootstrap CI) | True value |
|---|---|---|
| Total effect | 0.0369 (0.0088, 0.0644); p = 0.011 | 0.0342 |
| Natural direct effect | 0.0302 (0.0020, 0.0601); p = 0.052 | 0.0264 |
| Natural indirect effect | 0.0068 (−0.0044, 0.0177); p = 0.21 | 0.0078 |
| Proportion mediated | 18.3% (−13.9%, 85.6%) | 22.9% |

Analysis set: 1,088 participants with ≥3 composite values and 12-month MVPA. CIs are bias-corrected bootstrap (1,000 resamples). The structured intervention increased MVPA by 40.0 min/week more than self-guided (a path; true 40). Each additional min/week was associated with a 0.00017 SD/year faster cognitive slope (b path; true 0.0002). The product-of-coefficients estimate (0.0068) matched CAUSALMED's NIE exactly, as expected for linear models without exposure–mediator interaction (CDE = NDE; percentage due to interaction = 0).

Interpretation: the point estimates suggest about one-fifth of the intervention's cognitive benefit operates through increased physical activity, but the indirect effect's CI includes zero. The study was not powered for mediation.

Interpretation and caveats: measurement error in self-reported MVPA tends to attenuate the indirect effect. The mediator–outcome relationship is observational even within a randomized trial.

## 8. Safety
Source: `output/DSMB_report.rtf`. 778 adverse events (STRUCT 426, SG 352).

| | Structured (n = 600) | Self-guided (n = 600) |
|---|---|---|
| ≥1 AE | 303 (50.5%) | 268 (44.7%) |
| ≥1 serious AE | 22 (3.7%) | 24 (4.0%) |
| ≥1 related AE | 63 (10.5%) | 39 (6.5%) |

AEs were more frequent in the structured arm, mainly non-serious musculoskeletal pain (14.0 vs 12.9 per 100 PY) and falls (9.0 vs 8.1 per 100 PY), consistent with its higher exercise dose. Serious AEs were not increased. The negative binomial AE rate ratio is in table C3 of the DSMB report. No safety signal would warrant modifying the trial; continued monitoring of falls in the structured arm would be reasonable.

## 9. Software and reproducibility
SAS 9.4 (PROC MIXED, MI, MIANALYZE, PHREG, LIFETEST, CAUSALMED, POWER, GENMOD); An independent R replication script (`R/analysis_mirror.R`; lme4, lmerTest, survival, mediation) is provided. The harmonization and QC pipeline was independently re-implemented in Python, and its counts match the SAS results exactly.
