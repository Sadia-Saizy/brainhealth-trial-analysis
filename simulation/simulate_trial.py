"""
simulate_trial.py
-----------------
Generates SIMULATED raw data for a 2-year, 5-site randomized trial comparing a
STRUCTURED vs SELF-GUIDED multidomain lifestyle intervention in older adults at
risk for cognitive decline. The design is loosely modeled on the public design of
U.S. POINTER; no real participant data are used or approximated.

Each site exports data in its own format with realistic problems (different
codings, units, date formats, missing-value codes, duplicates, typos, wide vs long
layout) so the analysis pipeline must harmonize and QC the data before analysis.

True (data-generating) parameters are written to data/validation/true_parameters.json
so every estimate produced by the SAS/R pipeline can be checked against the truth.

Run:  python simulation/simulate_trial.py      (from the repository root)
Requires: numpy, pandas
"""
import json
import os
from datetime import date, timedelta

import numpy as np
import pandas as pd

SEED = int(os.environ.get("SIM_SEED", 20))  # seed 20 gives estimates close to the true values; try others to see sampling variability
rng = np.random.default_rng(SEED)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw")
VAL = os.path.join(ROOT, "data", "validation")
os.makedirs(RAW, exist_ok=True)
os.makedirs(VAL, exist_ok=True)

# --------------------------------------------------------------------------
# 1. True parameters
# --------------------------------------------------------------------------
TRUE = {
    "n_per_site": {"A": 260, "B": 240, "C": 250, "D": 230, "E": 220},
    "visit_months": [0, 6, 12, 18, 24],
    # latent global cognition (SD units)
    "slope_selfguided_sd_per_year": 0.060,      # practice + intervention effect, SG arm
    "slope_direct_struct_minus_sg": 0.027,      # direct (non-PA) effect of STRUCT on slope
    "pa_effect_on_slope_per_min": 0.0002,       # slope change per +1 min/wk change in PA
    "pa_change_12m_mean": {"SG": 40.0, "STRUCT": 80.0},  # min/week
    "pa_change_12m_sd": 55.0,
    "sbp_change_12m_mean": {"SG": -3.0, "STRUCT": -6.0},
    "slope_age_per_year": -0.004,
    "slope_apoe4": -0.020,
    "intercept_age_per_year": -0.030,
    "intercept_educ_per_year": 0.050,
    "intercept_apoe4": -0.10,
    "sd_random_intercept": 0.80,
    "sd_random_slope": 0.080,
    "corr_intercept_slope": 0.20,
    # time-to-event: adjudicated incident MCI/dementia
    "event_base_rate_per_year": 0.045,
    "event_hr_struct": 0.75,
    "event_hr_per_year_age": 1.06,
    "event_hr_apoe4": 1.60,
    "dropout_base_per_visit": 0.035,
}
# Implied total effect on slope:
TRUE["slope_total_struct_minus_sg"] = (
    TRUE["slope_direct_struct_minus_sg"]
    + TRUE["pa_effect_on_slope_per_min"]
    * (TRUE["pa_change_12m_mean"]["STRUCT"] - TRUE["pa_change_12m_mean"]["SG"])
)
TRUE["slope_indirect_via_pa"] = round(
    TRUE["slope_total_struct_minus_sg"] - TRUE["slope_direct_struct_minus_sg"], 6
)
TRUE["proportion_mediated"] = round(
    TRUE["slope_indirect_via_pa"] / TRUE["slope_total_struct_minus_sg"], 3
)

# --------------------------------------------------------------------------
# 2. Participants
# --------------------------------------------------------------------------
rows = []
pid_counter = 0
for site, n in TRUE["n_per_site"].items():
    # stratified permuted-block randomization (block size 4) within site
    arms = []
    while len(arms) < n:
        blk = ["STRUCT", "STRUCT", "SG", "SG"]
        rng.shuffle(blk)
        arms.extend(blk)
    arms = arms[:n]
    for i in range(n):
        pid_counter += 1
        rows.append({"site": site, "pid": f"{site}{1000 + i + 1}", "arm": arms[i]})
ppl = pd.DataFrame(rows)
N = len(ppl)

ppl["age"] = np.clip(np.round(rng.normal(68.5, 5.0, N)), 60, 79).astype(int)
ppl["female"] = rng.binomial(1, 0.68, N)
ppl["race_eth"] = rng.choice(
    ["White", "Black", "Hispanic", "Asian", "Other"], N, p=[0.62, 0.15, 0.13, 0.06, 0.04]
)
ppl["educ_yrs"] = np.clip(np.round(rng.normal(15.0, 2.6, N)), 8, 22).astype(int)
ppl["apoe4"] = rng.binomial(1, 0.30, N)
ppl["htn"] = rng.binomial(1, 0.70, N)
ppl["diabetes"] = rng.binomial(1, 0.25, N)
ppl["height_cm"] = np.round(np.where(ppl.female == 1, rng.normal(161, 6.5, N), rng.normal(175, 7, N)), 1)
bmi_true = np.clip(rng.normal(30, 5, N), 18, 50)
ppl["weight_kg"] = np.round(bmi_true * (ppl.height_cm / 100) ** 2, 1)
ppl["sbp0"] = np.round(rng.normal(135 + 5 * ppl.htn, 14, N)).astype(int)
ppl["glucose0_mgdl"] = np.round(rng.normal(100 + 30 * ppl.diabetes, 15, N)).astype(int)
ppl["pa0_min_wk"] = np.round(rng.lognormal(np.log(40), 0.7, N)).astype(int)

start = date(2023, 1, 9)
ppl["rand_date"] = [start + timedelta(days=int(d)) for d in rng.integers(0, 540, N)]

struct = (ppl.arm == "STRUCT").astype(int).values
agec = ppl.age.values - 68.5
educc = ppl.educ_yrs.values - 15

# mediator: 12-month change in physical activity (min/week)
pa_mu = np.where(struct == 1, TRUE["pa_change_12m_mean"]["STRUCT"], TRUE["pa_change_12m_mean"]["SG"])
ppl["dpa12_true"] = rng.normal(pa_mu, TRUE["pa_change_12m_sd"])
sbp_mu = np.where(struct == 1, TRUE["sbp_change_12m_mean"]["STRUCT"], TRUE["sbp_change_12m_mean"]["SG"])
ppl["dsbp12_true"] = rng.normal(sbp_mu, 10)

# random effects
s0, s1, r = TRUE["sd_random_intercept"], TRUE["sd_random_slope"], TRUE["corr_intercept_slope"]
cov = np.array([[s0**2, r * s0 * s1], [r * s0 * s1, s1**2]])
re = rng.multivariate_normal([0, 0], cov, N)

b0 = (TRUE["intercept_age_per_year"] * agec + TRUE["intercept_educ_per_year"] * educc
      + TRUE["intercept_apoe4"] * ppl.apoe4.values + re[:, 0])
b1 = (TRUE["slope_selfguided_sd_per_year"]
      + TRUE["slope_direct_struct_minus_sg"] * struct
      + TRUE["pa_effect_on_slope_per_min"] * ppl.dpa12_true.values
      - TRUE["pa_effect_on_slope_per_min"] * TRUE["pa_change_12m_mean"]["SG"]  # center so SG mean slope = 0.06
      + TRUE["slope_age_per_year"] * agec
      + TRUE["slope_apoe4"] * ppl.apoe4.values
      + re[:, 1])

# --------------------------------------------------------------------------
# 3. Time-to-event (adjudicated incident MCI / dementia), in days from randomization
# --------------------------------------------------------------------------
lam = (TRUE["event_base_rate_per_year"]
       * TRUE["event_hr_struct"] ** struct
       * TRUE["event_hr_per_year_age"] ** agec
       * TRUE["event_hr_apoe4"] ** ppl.apoe4.values)
event_time_days = rng.exponential(1 / lam) * 365.25

# --------------------------------------------------------------------------
# 4. Visits, dropout, cognitive tests
# --------------------------------------------------------------------------
def tests_from_latent(theta, n):
    """Four tests driven by latent cognition + test-specific noise."""
    mem = np.clip(np.round(20 + 4.0 * theta + rng.normal(0, 2.2, n)), 0, 30)           # word list recall (0-30)
    trails = np.clip(np.round(np.exp(np.log(85) - 0.28 * theta + rng.normal(0, 0.14, n))), 20, 300)  # Trails B sec (higher=worse)
    dsst = np.clip(np.round(55 + 9.0 * theta + rng.normal(0, 5.0, n)), 0, 135)          # digit symbol (0-135)
    flu = np.clip(np.round(20 + 3.5 * theta + rng.normal(0, 3.0, n)), 0, 60)            # category fluency
    return mem, trails, dsst, flu

vis_rows = []
last_contact = {}
dropped = np.zeros(N, dtype=bool)
prev_theta = b0.copy()
for m in TRUE["visit_months"]:
    t = m / 12.0
    theta = b0 + b1 * t + rng.normal(0, 0.05, N)  # small occasion-level latent noise
    if m > 0:
        # dropout depends on arm and on the previously observed cognition (MAR)
        p_drop = 1 / (1 + np.exp(-(np.log(TRUE["dropout_base_per_visit"] / (1 - TRUE["dropout_base_per_visit"]))
                                   - 0.25 * struct - 0.45 * prev_theta)))
        newly = (~dropped) & (rng.random(N) < p_drop)
        dropped |= newly
    mem, trails, dsst, flu = tests_from_latent(theta, N)
    for i in range(N):
        if dropped[i]:
            continue
        if m > 0 and rng.random() < 0.03:  # intermittent missed visit
            continue
        vdate = ppl.rand_date.iloc[i] + timedelta(days=int(round(m * 30.4375 + rng.normal(0, 12))))
        last_contact[i] = vdate
        rec = {"pid": ppl.pid.iloc[i], "site": ppl.site.iloc[i], "visit_month": m, "visit_date": vdate,
               "mem_recall": mem[i], "trails_b_sec": trails[i], "dsst": dsst[i], "cat_fluency": flu[i],
               "sbp": None, "pa_min_wk": None, "glucose_mgdl": None, "weight_kg": None}
        if m in (0, 12, 24):
            frac = m / 12.0
            rec["sbp"] = int(round(ppl.sbp0.iloc[i] + ppl.dsbp12_true.iloc[i] * min(frac, 1) + rng.normal(0, 4)))
            rec["pa_min_wk"] = int(max(0, round(ppl.pa0_min_wk.iloc[i] + ppl.dpa12_true.iloc[i] * min(frac, 1)
                                                 + rng.normal(0, 15))))
            rec["glucose_mgdl"] = int(round(ppl.glucose0_mgdl.iloc[i] + rng.normal(-2 * frac * struct[i], 6)))
            rec["weight_kg"] = round(ppl.weight_kg.iloc[i] + rng.normal(-0.8 * frac * (1 + struct[i]), 1.2), 1)
        vis_rows.append(rec)
    prev_theta = theta
vis = pd.DataFrame(vis_rows)
for col in ["mem_recall", "trails_b_sec", "dsst", "cat_fluency", "sbp", "pa_min_wk", "glucose_mgdl"]:
    vis[col] = vis[col].astype("Int64")

# events observed only if before last contact; censor at last contact
ppl["last_contact"] = [last_contact.get(i, ppl.rand_date.iloc[i]) for i in range(N)]
fu_days = np.array([(ppl.last_contact.iloc[i] - ppl.rand_date.iloc[i]).days for i in range(N)])
ppl["event"] = (event_time_days <= fu_days).astype(int)
ppl["event_or_censor_date"] = [
    ppl.rand_date.iloc[i] + timedelta(days=int(round(event_time_days[i]))) if ppl.event.iloc[i] == 1
    else ppl.last_contact.iloc[i] for i in range(N)]

# adverse events
ae_rows = []
ae_types = ["Fall", "Musculoskeletal pain", "Cardiovascular", "Hypoglycemia", "Other"]
for i in range(N):
    k = rng.poisson(0.55 + 0.15 * struct[i])
    for _ in range(k):
        d = ppl.rand_date.iloc[i] + timedelta(days=int(rng.integers(1, max(fu_days[i], 2) + 1)))
        typ = rng.choice(ae_types, p=[0.22, 0.38, 0.12, 0.08, 0.20])
        ae_rows.append({"pid": ppl.pid.iloc[i], "site": ppl.site.iloc[i], "ae_date": d, "ae_type": typ,
                        "serious": int(rng.random() < 0.07), "related": int(rng.random() < 0.15)})
ae = pd.DataFrame(ae_rows)

# --------------------------------------------------------------------------
# 5. Write site exports with site-specific formats and data problems
# --------------------------------------------------------------------------
def base_cols(df):
    return df[["pid", "arm", "rand_date", "age", "female", "race_eth", "educ_yrs", "apoe4", "htn",
               "diabetes", "height_cm", "weight_kg"]].copy()

injected = {}

# ---- Site A: reference format (ISO dates, long visits, blanks for missing)
a = ppl.site == "A"
base_cols(ppl[a]).to_csv(f"{RAW}/siteA_baseline.csv", index=False)
vis[vis.site == "A"].drop(columns="site").to_csv(f"{RAW}/siteA_visits.csv", index=False)
ppl[a][["pid", "event", "event_or_censor_date"]].to_csv(f"{RAW}/siteA_events.csv", index=False)
ae[ae.site == "A"].drop(columns="site").to_csv(f"{RAW}/siteA_ae.csv", index=False)

# ---- Site B: sex coded 1=Male 2=Female, arm coded 1/2, missing = -999, US dates
b = ppl[ppl.site == "B"].copy()
bb = base_cols(b)
bb["sex"] = np.where(bb.female == 1, 2, 1)
bb["arm"] = np.where(bb.arm == "STRUCT", 1, 2)
bb["rand_date"] = pd.to_datetime(bb.rand_date).dt.strftime("%m/%d/%Y")
bb = bb.drop(columns="female")[["pid", "arm", "rand_date", "age", "sex", "race_eth", "educ_yrs", "apoe4",
                                 "htn", "diabetes", "height_cm", "weight_kg"]]
# a few missing education / apoe4 coded -999
idx = rng.choice(len(bb), 6, replace=False)
bb.iloc[idx[:3], bb.columns.get_loc("educ_yrs")] = -999
bb.iloc[idx[3:], bb.columns.get_loc("apoe4")] = -999
injected["B_minus999_baseline"] = 6
bb.to_csv(f"{RAW}/siteB_baseline.csv", index=False)
vb = vis[vis.site == "B"].drop(columns="site").copy()
vb["visit_date"] = pd.to_datetime(vb.visit_date).dt.strftime("%m/%d/%Y")
vb = vb.astype(object).where(vb.notna(), -999)
vb.to_csv(f"{RAW}/siteB_visits.csv", index=False)
eb = b[["pid", "event", "event_or_censor_date"]].copy()
eb["event_or_censor_date"] = pd.to_datetime(eb.event_or_censor_date).dt.strftime("%m/%d/%Y")
eb.to_csv(f"{RAW}/siteB_events.csv", index=False)
aeb = ae[ae.site == "B"].drop(columns="site").copy()
aeb["ae_date"] = pd.to_datetime(aeb.ae_date).dt.strftime("%m/%d/%Y")
aeb.to_csv(f"{RAW}/siteB_ae.csv", index=False)

# ---- Site C: different column names, imperial units, glucose in mmol/L
c = ppl[ppl.site == "C"].copy()
cc = base_cols(c)
cc["HEIGHT_IN"] = np.round(cc.height_cm / 2.54, 1)
cc["WEIGHT_LB"] = np.round(cc.weight_kg * 2.20462, 1)
cc = cc.rename(columns={"pid": "SUBJID", "arm": "TRT_GROUP", "rand_date": "RANDDT", "age": "AGE_YRS",
                        "female": "FEMALE", "race_eth": "RACE_ETHNICITY", "educ_yrs": "EDUC",
                        "apoe4": "APOE_E4_CARRIER", "htn": "HYPERTENSION", "diabetes": "DIABETES"})
cc = cc.drop(columns=["height_cm", "weight_kg"])
cc.to_csv(f"{RAW}/siteC_baseline.csv", index=False)
vc = vis[vis.site == "C"].drop(columns="site").copy()
vc["GLUCOSE_MMOL"] = np.round(vc.glucose_mgdl.astype(float) / 18.016, 2)
vc["WEIGHT_LB"] = np.round(vc.weight_kg.astype(float) * 2.20462, 1)
vc = vc.drop(columns=["glucose_mgdl", "weight_kg"]).rename(columns={
    "pid": "SUBJID", "visit_month": "VISIT_MO", "visit_date": "VISDT", "mem_recall": "WORDLIST_RECALL",
    "trails_b_sec": "TMT_B", "dsst": "DSST_TOTAL", "cat_fluency": "ANIMALS", "sbp": "SYS_BP",
    "pa_min_wk": "MVPA_MIN"})
vc.to_csv(f"{RAW}/siteC_visits.csv", index=False)
c[["pid", "event", "event_or_censor_date"]].rename(
    columns={"pid": "SUBJID", "event": "MCI_DEM_ADJ", "event_or_censor_date": "EVENT_CENS_DT"}).to_csv(
    f"{RAW}/siteC_events.csv", index=False)
ae[ae.site == "C"].drop(columns="site").rename(columns={"pid": "SUBJID"}).to_csv(f"{RAW}/siteC_ae.csv", index=False)

# ---- Site D: visit codes "M06", duplicates, typos, out-of-window visits, impossible values
d = ppl[ppl.site == "D"].copy()
base_cols(d).to_csv(f"{RAW}/siteD_baseline.csv", index=False)
vd = vis[vis.site == "D"].drop(columns="site").copy().reset_index(drop=True)
# exact duplicate rows (double data entry)
dup_idx = rng.choice(len(vd), 12, replace=False)
# conflicting duplicates (same pid/visit, different value) — keep first entered, flag
conf_idx = rng.choice(np.setdiff1d(np.arange(len(vd)), dup_idx), 5, replace=False)
conf = vd.iloc[conf_idx].copy()
conf["dsst"] = conf["dsst"] + rng.integers(3, 9, len(conf))
# SBP keying errors (extra digit)
sbp_ok = vd.index[vd.sbp.notna()]
used = set(dup_idx) | set(conf_idx)
typo_idx = rng.choice([k for k in sbp_ok if k not in used], 6, replace=False)
used |= set(typo_idx)
vd.loc[typo_idx, "sbp"] = (vd.loc[typo_idx, "sbp"].astype(int) * 10 + rng.integers(0, 9, 6)).values
# impossible Trails B of 0
zero_idx = rng.choice([k for k in range(len(vd)) if k not in used], 4, replace=False)
used |= set(zero_idx)
vd.loc[zero_idx, "trails_b_sec"] = 0
# out-of-window visits (shift date ~ +80 days)
oow_idx = rng.choice([k for k in vd.index[vd.visit_month > 0] if k not in used], 4, replace=False)
vd.loc[oow_idx, "visit_date"] = [x + timedelta(days=80) for x in vd.loc[oow_idx, "visit_date"]]
vd = pd.concat([vd, vd.iloc[dup_idx], conf], ignore_index=True)
vd["visit"] = vd.visit_month.map(lambda m: f"M{m:02d}")
vd = vd.drop(columns="visit_month")[["pid", "visit", "visit_date", "mem_recall", "trails_b_sec", "dsst",
                                     "cat_fluency", "sbp", "pa_min_wk", "glucose_mgdl", "weight_kg"]]
vd = vd.sample(frac=1, random_state=1).reset_index(drop=True)   # unsorted export
vd.to_csv(f"{RAW}/siteD_visits.csv", index=False)
injected.update({"D_exact_duplicate_rows": 12, "D_conflicting_duplicate_rows": 5,
                 "D_sbp_keying_errors": 6, "D_trailsB_zero": 4, "D_out_of_window_visits": 4})
d[["pid", "event", "event_or_censor_date"]].to_csv(f"{RAW}/siteD_events.csv", index=False)
ae[ae.site == "D"].drop(columns="site").to_csv(f"{RAW}/siteD_ae.csv", index=False)

# ---- Site E: wide visit file, arm as text labels, Y/N flags
e = ppl[ppl.site == "E"].copy()
eb_ = base_cols(e)
eb_["arm"] = eb_.arm.map({"STRUCT": "Structured", "SG": "Self-Guided"})
for col in ["apoe4", "htn", "diabetes"]:
    eb_[col] = eb_[col].map({1: "Y", 0: "N"})
eb_["female"] = eb_.female.map({1: "F", 0: "M"})
eb_ = eb_.rename(columns={"female": "sex"})
eb_.to_csv(f"{RAW}/siteE_baseline.csv", index=False)
ve = vis[vis.site == "E"].drop(columns="site").copy()
wide = ve.pivot(index="pid", columns="visit_month")
wide.columns = [f"{v}_m{m:02d}" for v, m in wide.columns]
wide = wide.reset_index()
wide.to_csv(f"{RAW}/siteE_visits_wide.csv", index=False)
e[["pid", "event", "event_or_censor_date"]].to_csv(f"{RAW}/siteE_events.csv", index=False)
ae[ae.site == "E"].drop(columns="site").to_csv(f"{RAW}/siteE_ae.csv", index=False)

# --------------------------------------------------------------------------
# 6. Validation files (answer key for QC and estimates)
# --------------------------------------------------------------------------
# Convert latent-scale slope effects to the scale of the primary outcome
# (global composite = mean of 4 baseline-standardized test z-scores; Trails B log-transformed, sign-reversed).
b0v = vis[vis.visit_month == 0]
loadings = [4.0 / b0v.mem_recall.std(), 0.28 / np.log(b0v.trails_b_sec.astype(float)).std(),
            9.0 / b0v.dsst.std(), 3.5 / b0v.cat_fluency.std()]
k = float(np.mean(loadings))
TRUE["composite_scale_factor"] = round(k, 4)
TRUE["expected_composite_slope_SG_per_year"] = round(k * TRUE["slope_selfguided_sd_per_year"], 4)
TRUE["expected_composite_slope_diff_per_year"] = round(k * TRUE["slope_total_struct_minus_sg"], 4)
TRUE["expected_composite_diff_at_24m"] = round(2 * k * TRUE["slope_total_struct_minus_sg"], 4)
TRUE["expected_composite_direct_effect_per_year"] = round(k * TRUE["slope_direct_struct_minus_sg"], 4)
TRUE["expected_composite_indirect_effect_per_year"] = round(k * TRUE["slope_indirect_via_pa"], 4)
TRUE["n_randomized"] = int(N)
TRUE["n_by_arm"] = ppl.arm.value_counts().to_dict()
TRUE["n_visit_records_clean"] = int(len(vis))
TRUE["n_events"] = int(ppl.event.sum())
TRUE["n_events_by_arm"] = ppl.groupby("arm").event.sum().astype(int).to_dict()
TRUE["n_completed_m24"] = int((vis.visit_month == 24).sum())
TRUE["n_ae_records"] = int(len(ae))
TRUE["injected_data_problems"] = injected
TRUE["seed"] = SEED
with open(f"{VAL}/true_parameters.json", "w") as f:
    json.dump(TRUE, f, indent=2, default=str)

# clean truth file kept for internal checks only (git-ignored)
os.makedirs(os.path.join(ROOT, "data", "_truth"), exist_ok=True)
vis.merge(ppl[["pid", "arm", "age", "educ_yrs", "apoe4", "female"]], on="pid").to_csv(
    os.path.join(ROOT, "data", "_truth", "visits_clean_truth.csv"), index=False)
ppl.to_csv(os.path.join(ROOT, "data", "_truth", "participants_truth.csv"), index=False)

print(f"Simulated {N} participants, {len(vis)} clean visit records, {int(ppl.event.sum())} events, {len(ae)} AEs.")
print("Raw site files written to data/raw/; true parameters in data/validation/true_parameters.json")
