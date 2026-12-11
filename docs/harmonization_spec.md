# Data Harmonization Specification

Five sites exported data in different layouts. This document maps each site's raw export to the **common data model (CDM)** used for analysis. Program: `sas/01_import_harmonize.sas`.

## 1. Common data model

### `work.base` / `derived.adsl` — one row per participant
| Variable | Type | Definition / coding |
|---|---|---|
| `pid` | char(8) | Participant ID (site letter + 4 digits) |
| `site` | char(1) | A–E |
| `arm` | char(6) | `STRUCT` or `SG` |
| `trt` | num | 1 = STRUCT, 0 = SG |
| `rand_date` | SAS date | Randomization date |
| `age` | num | Age at randomization (years) |
| `female` | num | 1 = female, 0 = male |
| `race_eth` | char(10) | White / Black / Hispanic / Asian / Other |
| `educ_yrs` | num | Years of education |
| `apoe4` | num | 1 = ≥1 ε4 allele, 0 = none |
| `htn`, `diabetes` | num | 1 = yes, 0 = no |
| `height_cm`, `weight_kg`, `bmi` | num | Metric; BMI = kg / m² |

### `work.visits` / `derived.adcog` — one row per participant per visit
| Variable | Type | Definition / units |
|---|---|---|
| `pid`, `site` | char | |
| `visit_month` | num | Scheduled visit: 0, 6, 12, 18, 24 |
| `visit_date` | SAS date | Actual visit date |
| `mem_recall` | num | Word-list delayed recall, 0–30 |
| `trails_b_sec` | num | Trail Making Test B, seconds (higher = worse) |
| `dsst` | num | Digit Symbol Substitution, 0–135 |
| `cat_fluency` | num | Category (animal) fluency, words/60 s |
| `sbp` | num | Systolic BP, mmHg (months 0, 12, 24) |
| `pa_min_wk` | num | MVPA, min/week (months 0, 12, 24) |
| `glucose_mgdl` | num | Fasting glucose, mg/dL (months 0, 12, 24) |
| `weight_kg` | num | Weight, kg (months 0, 12, 24) |

### `work.events` — one row per participant
`pid`, `event` (1 = adjudicated incident MCI/dementia, 0 = censored), `event_date`

### `work.ae` — one row per adverse event
`pid`, `ae_date`, `ae_type`, `serious` (0/1), `related` (0/1)

## 2. Site-specific mappings

| Site | Issue in raw export | Harmonization rule |
|---|---|---|
| **A** | Reference format (ISO dates, long visit file) | Read as is |
| **B** | `sex` coded 1 = Male, 2 = Female | `female = (sex = 2)` |
| B | `arm` coded 1/2 | 1 → STRUCT, 2 → SG (per site codebook) |
| B | Missing values coded `-999` (baseline and visits) | Recode to `.` for all numeric variables |
| B | Dates as MM/DD/YYYY | Read with `MMDDYY10.` informat |
| **C** | Different variable names (`SUBJID`, `TRT_GROUP`, `TMT_B`, `ANIMALS`, …) | Rename to CDM names (full map in program) |
| C | Height in inches, weight in pounds | `height_cm = in × 2.54`; `weight_kg = lb / 2.20462` |
| C | Glucose in mmol/L | `glucose_mgdl = mmol × 18.016` (rounded) |
| C | Event variables `MCI_DEM_ADJ`, `EVENT_CENS_DT` | Rename to `event`, `event_date` |
| **D** | Visit labeled `M00`, `M06`, … | `visit_month = input(substr(visit,2), 2.)` |
| D | Unsorted export with exact and conflicting duplicates | Handled in QC (`02_qc.sas`) |
| D | Keying errors, impossible values, out-of-window dates | Handled in QC (`02_qc.sas`) |
| **E** | Wide visit file (`mem_recall_m00` … `weight_kg_m24`) | Transpose to long with arrays; drop rows where all measures are missing |
| E | `arm` = "Structured"/"Self-Guided" | → STRUCT / SG |
| E | `sex` = F/M; `apoe4`, `htn`, `diabetes` = Y/N | → 1/0 |

## 3. Unit and plausibility ranges (applied after harmonization)
| Variable | Valid range | Action if outside |
|---|---|---|
| `age` | 60–79 | Query; keep |
| `mem_recall` | 0–30 | Set missing, log |
| `trails_b_sec` | 15–300 | Set missing, log (0 = impossible) |
| `dsst` | 0–135 | Set missing, log |
| `cat_fluency` | 0–60 | Set missing, log |
| `sbp` | 60–250 | Set missing, log (likely keying error) |
| `pa_min_wk` | 0–2000 | Set missing, log |
| `glucose_mgdl` | 40–500 | Set missing, log |
| `weight_kg` | 35–250 | Set missing, log |
| `visit_date − (rand_date + 30.4375 × visit_month)` | ±45 days | Flag `oow = 1`; keep for ITT |
