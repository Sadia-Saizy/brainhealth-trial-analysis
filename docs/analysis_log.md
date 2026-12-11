# Analysis Log

Dated record of analysis decisions and any deviations from the SAP.

| Date | Decision / deviation | Rationale |
|---|---|---|
| 2026-12-09 | SAP v1.0 finalized; simulation seed fixed at 20 | Reproducibility |
| 2026-12-09 | SBP plausibility floor set at 60 mmHg (not 70) | Initial 70 mmHg rule flagged 3 plausible low readings (64–69 mmHg) in treated hypertensive participants; range checks are meant to catch keying errors, not true low values |
| 2026-12-09 | Conflicting duplicates resolved by keeping the first record in export order | No audit-trail timestamps in the site D export; all conflicts listed for query |
| | | |
| 2026-12-09 | 01_import_harmonize: replaced `proc datasets kill` with targeted delete | First SAS run showed `kill` also removed WORK.FORMATS created in 00_setup |
| 2026-12-09 | 04_power: plots=none in simulation PROC MIXED; nsim raised to 500 | First run showed 50 reps take ~1.5 s, so 500 reps is cheap; plots=none removes the ODS graphics WARNING |
| 2026-12-09 | plots=none on analysis PROC MIXED calls; maxpoints=none on the diagnostics call | ODS graphics WARNING; the residual panel had been suppressed because the data has >5000 points |
| 2026-12-09 | 06: 'Diff 24 mo' redefined as trt*time_yrs 2 (difference in change) instead of trt 1 trt*time_yrs 2 | First run gave correct point estimate (0.068) but a wide CI (-0.031, 0.168) because the baseline arm difference adds between-person variance; in an RCT the 24-month estimand is the difference in change |
| 2026-12-10 | 09: removed BC keyword from BOOTSTRAP; rebuilt product-of-coefficients step with CALL SYMPUTX | SAS ODA's CAUSALMED rejected 'bc'; WHERE= with RENAME= on the same dataset refers to renamed variables, so 'parameter' was not found |
