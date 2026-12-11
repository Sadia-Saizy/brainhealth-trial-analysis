"""
expected_qc_counts.py
Independent Python re-implementation of the harmonization and QC rules in
sas/01_import_harmonize.sas and sas/02_qc.sas. It produces the counts that a
correct SAS run must reproduce (compare with derived.qc_summary).
Run from the repository root:  python validation/expected_qc_counts.py
"""
import json
import numpy as np
import pandas as pd

R = "data/raw"
def d(x, fmt=None):
    return pd.to_datetime(x, format=fmt)

# ---- baseline
A = pd.read_csv(f"{R}/siteA_baseline.csv"); D = pd.read_csv(f"{R}/siteD_baseline.csv")
B = pd.read_csv(f"{R}/siteB_baseline.csv").replace(-999, np.nan)
B["female"] = np.where(B.sex.isna(), np.nan, (B.sex == 2).astype(float))
B["arm"] = B.arm.map({1: "STRUCT", 2: "SG"}); B["rand_date"] = d(B.rand_date, "%m/%d/%Y")
C = pd.read_csv(f"{R}/siteC_baseline.csv").rename(columns={
    "SUBJID": "pid", "TRT_GROUP": "arm", "RANDDT": "rand_date", "AGE_YRS": "age", "FEMALE": "female",
    "RACE_ETHNICITY": "race_eth", "EDUC": "educ_yrs", "APOE_E4_CARRIER": "apoe4", "HYPERTENSION": "htn",
    "DIABETES": "diabetes"})
E = pd.read_csv(f"{R}/siteE_baseline.csv")
E["arm"] = E.arm.map({"Structured": "STRUCT", "Self-Guided": "SG"}); E["female"] = (E.sex == "F").astype(int)
for c in ["apoe4", "htn", "diabetes"]:
    E[c] = (E[c] == "Y").astype(int)
for x in (A, D, C, E):
    x["rand_date"] = d(x.rand_date)
base = pd.concat([A, B, C, D, E], ignore_index=True)[["pid", "arm", "rand_date", "age", "educ_yrs", "apoe4"]]

# ---- visits
cols = ["pid", "visit_month", "visit_date", "mem_recall", "trails_b_sec", "dsst", "cat_fluency",
        "sbp", "pa_min_wk", "glucose_mgdl", "weight_kg"]
vA = pd.read_csv(f"{R}/siteA_visits.csv"); vA["visit_date"] = d(vA.visit_date)
vB = pd.read_csv(f"{R}/siteB_visits.csv").replace(-999, np.nan); vB["visit_date"] = d(vB.visit_date, "%m/%d/%Y")
vC = pd.read_csv(f"{R}/siteC_visits.csv")
vC.columns = cols[:9] + ["glu_mmol", "wt_lb"]
vC["glucose_mgdl"] = (vC.glu_mmol * 18.016).round(); vC["weight_kg"] = (vC.wt_lb / 2.20462).round(1)
vC["visit_date"] = d(vC.visit_date); vC = vC[cols]
vD = pd.read_csv(f"{R}/siteD_visits.csv"); vD["visit_month"] = vD.visit.str[1:].astype(int)
vD["visit_date"] = d(vD.visit_date); vD = vD[cols]
w = pd.read_csv(f"{R}/siteE_visits_wide.csv")
long = []
for m in [0, 6, 12, 18, 24]:
    t = pd.DataFrame({"pid": w.pid, "visit_month": m})
    t["visit_date"] = d(w[f"visit_date_m{m:02d}"])
    for c in cols[3:]:
        t[c] = w[f"{c}_m{m:02d}"]
    long.append(t[t.visit_date.notna() | t[cols[3:7]].notna().any(axis=1)])
vE = pd.concat(long)
vis = pd.concat([vA[cols], vB[cols], vC, vD, vE], ignore_index=True)
vis["rec_seq"] = np.arange(len(vis))

# ---- QC
n_raw = len(vis)
dedup = vis.drop_duplicates(subset=cols, keep="first")
n_exact = n_raw - len(dedup)
dedup = dedup.sort_values(["pid", "visit_month", "rec_seq"])
g = dedup.groupby(["pid", "visit_month"]).size()
n_conf_pairs = int((g > 1).sum())
clean = dedup.drop_duplicates(subset=["pid", "visit_month"], keep="first").copy()
rng = {"mem_recall": (0, 30), "trails_b_sec": (15, 300), "dsst": (0, 135), "cat_fluency": (0, 60),
       "sbp": (60, 250), "pa_min_wk": (0, 2000), "glucose_mgdl": (40, 500), "weight_kg": (35, 250)}
n_range = 0
for c, (lo, hi) in rng.items():
    bad = clean[c].notna() & ((clean[c] < lo) | (clean[c] > hi))
    n_range += int(bad.sum()); clean.loc[bad, c] = np.nan
clean = clean.merge(base, on="pid", how="inner")
target = clean.rand_date + pd.to_timedelta((clean.visit_month * 30.4375).round(), unit="D")
n_oow = int(((clean.visit_date - target).dt.days.abs() > 45).sum())
n_base_issues = int(base.educ_yrs.isna().sum() + base.apoe4.isna().sum() + (~base.age.between(60, 79)).sum())
n_orphans = int((~dedup.pid.isin(base.pid)).sum())

out = {"raw_visit_rows": n_raw, "exact_duplicate_rows_removed": n_exact,
       "conflicting_duplicate_pid_visit_pairs": n_conf_pairs, "values_failing_range_checks": n_range,
       "orphan_visit_records": n_orphans, "visits_outside_window": n_oow,
       "baseline_issues": n_base_issues, "clean_visit_records": len(clean),
       "participants": len(base)}
print(json.dumps(out, indent=2))
json.dump(out, open("data/validation/expected_qc_counts.json", "w"), indent=2)
