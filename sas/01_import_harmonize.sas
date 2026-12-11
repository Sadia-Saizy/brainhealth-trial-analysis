/*============================================================================
  Program : 01_import_harmonize.sas
  Purpose : Read the five site exports and harmonize them to the common data
            model (CDM) defined in docs/harmonization_spec.md.
  Inputs  : data/raw/site*_*.csv
  Outputs : derived.base_raw, derived.visits_raw, derived.events, derived.ae
  Notes   : Explicit DATA-step INPUT (not PROC IMPORT) so that variable types,
            lengths, and informats are controlled and documented.
            rec_seq keeps the original export order for duplicate resolution.
============================================================================*/

/*--------------------------------------------------------------------------
  1. BASELINE
--------------------------------------------------------------------------*/

/* Sites A and D: reference layout */
%macro read_base_std(site=);
  data base_&site;
    infile "&raw/site&site._baseline.csv" dsd firstobs=2 truncover;
    length pid $8 site $1 arm $6 race_eth $10;
    input pid $ arm $ rand_date :yymmdd10. age female race_eth $ educ_yrs
          apoe4 htn diabetes height_cm weight_kg;
    site = "&site";
    format rand_date date9.;
  run;
%mend;
%read_base_std(site=A)
%read_base_std(site=D)

/* Site B: sex 1=M/2=F, arm 1/2, -999 = missing, MM/DD/YYYY dates */
data base_B;
  infile "&raw/siteB_baseline.csv" dsd firstobs=2 truncover;
  length pid $8 site $1 arm $6 race_eth $10;
  input pid $ arm_code rand_date :mmddyy10. age sex race_eth $ educ_yrs
        apoe4 htn diabetes height_cm weight_kg;
  array nn{*} age sex educ_yrs apoe4 htn diabetes height_cm weight_kg;
  do _i = 1 to dim(nn);
    if nn{_i} = -999 then nn{_i} = .;
  end;
  if arm_code = 1 then arm = 'STRUCT';
  else if arm_code = 2 then arm = 'SG';
  if not missing(sex) then female = (sex = 2);
  site = 'B';
  format rand_date date9.;
  drop arm_code sex _i;
run;

/* Site C: renamed variables, imperial units.
   Raw -> CDM: SUBJID->pid, TRT_GROUP->arm, RANDDT->rand_date, AGE_YRS->age,
   FEMALE->female, RACE_ETHNICITY->race_eth, EDUC->educ_yrs,
   APOE_E4_CARRIER->apoe4, HYPERTENSION->htn, DIABETES->diabetes,
   HEIGHT_IN->height_cm (x2.54), WEIGHT_LB->weight_kg (/2.20462)          */
data base_C;
  infile "&raw/siteC_baseline.csv" dsd firstobs=2 truncover;
  length pid $8 site $1 arm $6 race_eth $10;
  input pid $ arm $ rand_date :yymmdd10. age female race_eth $ educ_yrs
        apoe4 htn diabetes height_in weight_lb;
  height_cm = round(height_in * 2.54, 0.1);
  weight_kg = round(weight_lb / 2.20462, 0.1);
  site = 'C';
  format rand_date date9.;
  drop height_in weight_lb;
run;

/* Site E: text codes */
data base_E;
  infile "&raw/siteE_baseline.csv" dsd firstobs=2 truncover;
  length pid $8 site $1 arm $6 race_eth $10 arm_txt $12 sex_c apoe_c htn_c dm_c $1;
  input pid $ arm_txt $ rand_date :yymmdd10. age sex_c $ race_eth $ educ_yrs
        apoe_c $ htn_c $ dm_c $ height_cm weight_kg;
  select (upcase(arm_txt));
    when ('STRUCTURED')  arm = 'STRUCT';
    when ('SELF-GUIDED') arm = 'SG';
    otherwise put 'WARNING: unknown arm label ' pid= arm_txt=;
  end;
  if sex_c in ('F','M') then female = (sex_c = 'F');
  if apoe_c in ('Y','N') then apoe4    = (apoe_c = 'Y');
  if htn_c  in ('Y','N') then htn      = (htn_c  = 'Y');
  if dm_c   in ('Y','N') then diabetes = (dm_c   = 'Y');
  site = 'E';
  format rand_date date9.;
  drop arm_txt sex_c apoe_c htn_c dm_c;
run;

data derived.base_raw;
  retain pid site arm trt rand_date age female race_eth educ_yrs apoe4 htn
         diabetes height_cm weight_kg bmi;
  set base_A base_B base_C base_D base_E;
  trt = (arm = 'STRUCT');
  if height_cm > 0 then bmi = round(weight_kg / (height_cm/100)**2, 0.1);
  label trt = 'Randomized arm (1=STRUCT, 0=SG)'  bmi = 'BMI (kg/m2)';
  format trt trtf.;
run;

/*--------------------------------------------------------------------------
  2. VISITS (long format: one row per participant-visit)
--------------------------------------------------------------------------*/
%let vis_vars = mem_recall trails_b_sec dsst cat_fluency sbp pa_min_wk glucose_mgdl weight_kg;

/* Site A: reference */
data vis_A;
  infile "&raw/siteA_visits.csv" dsd firstobs=2 truncover;
  length pid $8 site $1;
  input pid $ visit_month visit_date :yymmdd10. &vis_vars;
  site = 'A';
run;

/* Site B: US dates and -999 */
data vis_B;
  infile "&raw/siteB_visits.csv" dsd firstobs=2 truncover;
  length pid $8 site $1;
  input pid $ visit_month visit_date :mmddyy10. &vis_vars;
  array nn{*} &vis_vars;
  do _i = 1 to dim(nn);
    if nn{_i} = -999 then nn{_i} = .;
  end;
  site = 'B';
  drop _i;
run;

/* Site C: renamed variables, pounds, glucose in mmol/L
   WORDLIST_RECALL->mem_recall, TMT_B->trails_b_sec, DSST_TOTAL->dsst,
   ANIMALS->cat_fluency, SYS_BP->sbp, MVPA_MIN->pa_min_wk,
   GLUCOSE_MMOL->glucose_mgdl (x18.016), WEIGHT_LB->weight_kg (/2.20462)  */
data vis_C;
  infile "&raw/siteC_visits.csv" dsd firstobs=2 truncover;
  length pid $8 site $1;
  input pid $ visit_month visit_date :yymmdd10. mem_recall trails_b_sec dsst
        cat_fluency sbp pa_min_wk glucose_mmol weight_lb;
  if not missing(glucose_mmol) then glucose_mgdl = round(glucose_mmol * 18.016);
  if not missing(weight_lb)    then weight_kg    = round(weight_lb / 2.20462, 0.1);
  site = 'C';
  drop glucose_mmol weight_lb;
run;

/* Site D: visit code 'M06' etc. (duplicates/typos handled in 02_qc.sas) */
data vis_D;
  infile "&raw/siteD_visits.csv" dsd firstobs=2 truncover;
  length pid $8 site $1 visit $3;
  input pid $ visit $ visit_date :yymmdd10. &vis_vars;
  visit_month = input(substr(visit, 2), 2.);
  site = 'D';
  drop visit;
run;

/* Site E: wide -> long */
data vis_E;
  infile "&raw/siteE_visits_wide.csv" dsd firstobs=2 truncover;
  length pid $8 site $1;
  input pid $ (vdt1-vdt5) (:yymmdd10.)
        mem1-mem5 trl1-trl5 dss1-dss5 flu1-flu5 sbp1-sbp5
        pam1-pam5 glu1-glu5 wgt1-wgt5;
  array vdt{5} vdt1-vdt5;  array mem{5} mem1-mem5;  array trl{5} trl1-trl5;
  array dss{5} dss1-dss5;  array flu{5} flu1-flu5;  array sb{5}  sbp1-sbp5;
  array pam{5} pam1-pam5;  array glu{5} glu1-glu5;  array wgt{5} wgt1-wgt5;
  site = 'E';
  do _j = 1 to 5;
    visit_month  = (_j - 1) * 6;
    visit_date   = vdt{_j};
    mem_recall   = mem{_j};  trails_b_sec = trl{_j};  dsst      = dss{_j};
    cat_fluency  = flu{_j};  sbp          = sb{_j};   pa_min_wk = pam{_j};
    glucose_mgdl = glu{_j};  weight_kg    = wgt{_j};
    /* a visit exists only if it has a date or any measurement */
    if not missing(visit_date) or n(mem_recall, trails_b_sec, dsst, cat_fluency) > 0 then output;
  end;
  keep pid site visit_month visit_date &vis_vars;
run;

data derived.visits_raw;
  retain pid site visit_month visit_date &vis_vars rec_seq;
  set vis_A vis_B vis_C vis_D vis_E;
  rec_seq = _n_;                       /* original export order */
  format visit_date date9.;
  label rec_seq = 'Record order in site export';
run;

/*--------------------------------------------------------------------------
  3. EVENTS (adjudicated incident MCI/dementia) and 4. ADVERSE EVENTS
--------------------------------------------------------------------------*/
%macro read_events(site=, dtinf=yymmdd10.);
  data ev_&site;
    infile "&raw/site&site._events.csv" dsd firstobs=2 truncover;
    length pid $8 site $1;
    input pid $ event event_date :&dtinf;
    site = "&site";
  run;
%mend;
%read_events(site=A)
%read_events(site=B, dtinf=mmddyy10.)
%read_events(site=C)            /* SUBJID, MCI_DEM_ADJ, EVENT_CENS_DT */
%read_events(site=D)
%read_events(site=E)

data derived.events;
  set ev_A ev_B ev_C ev_D ev_E;
  format event_date date9.;
  label event = 'Adjudicated incident MCI/dementia (1=event, 0=censored)'
        event_date = 'Date of event or censoring';
run;

%macro read_ae(site=, dtinf=yymmdd10.);
  data ae_&site;
    infile "&raw/site&site._ae.csv" dsd firstobs=2 truncover;
    length pid $8 site $1 ae_type $25;
    input pid $ ae_date :&dtinf ae_type $ serious related;
    site = "&site";
  run;
%mend;
%read_ae(site=A)
%read_ae(site=B, dtinf=mmddyy10.)
%read_ae(site=C)
%read_ae(site=D)
%read_ae(site=E)

data derived.ae;
  set ae_A ae_B ae_C ae_D ae_E;
  format ae_date date9.;
run;

/*--------------------------------------------------------------------------
  5. Harmonization check: record counts by site
--------------------------------------------------------------------------*/
title "Harmonization check: records read per site";
proc sql;
  select b.site, b.n_participants, v.n_visit_rows, e.n_event_rows, a.n_ae_rows
  from (select site, count(*) as n_participants from derived.base_raw group by site) as b
       left join (select site, count(*) as n_visit_rows from derived.visits_raw group by site) as v on b.site = v.site
       left join (select site, count(*) as n_event_rows from derived.events group by site) as e on b.site = e.site
       left join (select site, count(*) as n_ae_rows from derived.ae group by site) as a on b.site = a.site;
quit;
title;

proc datasets lib=work nolist; delete base_: vis_: ev_: ae_:; quit;   /* keep WORK.FORMATS */
