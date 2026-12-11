/*============================================================================
  Program : 03_derive.sas
  Purpose : Build analysis datasets (SAP section 2.1, 4).
            derived.adcog - one row per participant-visit, cognitive z-scores,
                            global composite, time since randomization
            derived.adsl  - one row per participant: baseline covariates,
                            analysis-population flags, mediator, survival time,
                            individual composite slope (two-stage / mediation)
  Inputs  : derived.base, derived.visits, derived.events
============================================================================*/

/*--------------------------------------------------------------------------
  1. Pooled baseline mean/SD of each test (both arms, all sites)
--------------------------------------------------------------------------*/
data vis1;
  set derived.visits;
  if trails_b_sec > 0 then ltrails = -log(trails_b_sec);   /* higher = better */
run;

proc means data=vis1(where=(visit_month = 0)) noprint;
  var mem_recall ltrails dsst cat_fluency;
  output out=bl_stats mean=m_mem m_trl m_dss m_flu std=s_mem s_trl s_dss s_flu;
run;

/* centering constants for covariates */
proc sql noprint;
  select mean(age), mean(educ_yrs) into :age_mean trimmed, :educ_mean trimmed
  from derived.base;
quit;
%put NOTE: centering age at &age_mean, education at &educ_mean;

/*--------------------------------------------------------------------------
  2. ADCOG: z-scores, composite, time
--------------------------------------------------------------------------*/
data adcog0;
  if _n_ = 1 then set bl_stats(drop=_type_ _freq_);
  set vis1;
  z_memory = (mem_recall  - m_mem) / s_mem;
  z_exec   = (ltrails     - m_trl) / s_trl;
  z_speed  = (dsst        - m_dss) / s_dss;
  z_lang   = (cat_fluency - m_flu) / s_flu;
  n_tests  = n(z_memory, z_exec, z_speed, z_lang);
  if n_tests >= &min_tests then comp = mean(z_memory, z_exec, z_speed, z_lang);
  time_yrs = (visit_date - rand_date) / 365.25;
  label z_memory = 'Memory z (word-list recall)'
        z_exec   = 'Executive z (Trails B, log, reversed)'
        z_speed  = 'Processing speed z (DSST)'
        z_lang   = 'Language z (category fluency)'
        comp     = 'Global cognitive composite (SD units)'
        time_yrs = 'Years since randomization';
  drop m_: s_:;
run;

proc sql;
  create table derived.adcog as
  select c.*, b.site as site_b, b.age, b.female, b.educ_yrs, b.apoe4, b.htn,
         b.diabetes, b.bmi,
         b.age - &age_mean     as age_c  label='Age, centered',
         b.educ_yrs - &educ_mean as educ_c label='Education, centered',
         (b.age >= 70)         as age70  label='Age >= 70'
  from adcog0 as c inner join derived.base as b on c.pid = b.pid
  order by c.pid, c.visit_month;
quit;

data bl_comp;
  set derived.adcog;
  where visit_month = 0;
  keep pid comp;
  rename comp = comp_bl;
run;

data derived.adcog;
  merge derived.adcog bl_comp;
  by pid;
  chg = comp - comp_bl;
  length visitc $3;
  visitc = put(visit_month, z2.);
  label comp_bl = 'Baseline composite' chg = 'Change in composite from baseline';
  drop site_b;
run;

/*--------------------------------------------------------------------------
  3. Participant-level variables
--------------------------------------------------------------------------*/
/* mediator & risk factors: change from 0 to 12 months */
proc transpose data=derived.visits(where=(visit_month in (0,12))) out=pa_w(drop=_name_) prefix=pa_m;
  by pid; id visit_month; var pa_min_wk;
run;
proc transpose data=derived.visits(where=(visit_month in (0,12))) out=sbp_w(drop=_name_) prefix=sbp_m;
  by pid; id visit_month; var sbp;
run;

/* follow-up status */
proc sql;
  create table fu as
  select pid,
         max(visit_month = 24)                             as has_m24,
         max(visit_month = 24 and oow = 0)                 as m24_in_window,
         sum(visit_month > 0 and not missing(comp))        as n_fu_comp,
         max(visit_month = 0 and not missing(comp))        as has_bl_comp,
         sum(not missing(comp))                            as n_comp
  from derived.adcog group by pid
  order by pid;
quit;

/* individual OLS slope of composite (participants with >= 3 composite values) */
proc sql;
  create table regdata as
  select c.pid, c.comp, c.time_yrs
  from derived.adcog as c inner join fu as f on c.pid = f.pid
  where not missing(c.comp) and f.n_comp >= 3
  order by c.pid, c.time_yrs;
quit;

proc reg data=regdata
         outest=slopes(keep=pid time_yrs rename=(time_yrs=slope_ols)) noprint;
  by pid;
  model comp = time_yrs;
run;
quit;

proc sort data=derived.base;   by pid; run;
proc sort data=derived.events; by pid; run;

data adsl0;
  merge derived.base(in=inb) pa_w sbp_w fu slopes
        derived.events(keep=pid event event_date);
  by pid;
  if inb;
run;

data derived.adsl;
  set adsl0;
  age_c  = age - &age_mean;
  educ_c = educ_yrs - &educ_mean;
  age70  = (age >= 70);
  /* analysis populations */
  itt  = 1;
  mitt = (has_bl_comp = 1 and n_fu_comp >= 1);
  pp   = (mitt = 1 and m24_in_window = 1);
  /* mediator: 12-month change in MVPA */
  pa0   = pa_m0;
  dpa12 = pa_m12 - pa_m0;
  dsbp12 = sbp_m12 - sbp_m0;
  if n_comp < 3 then slope_ols = .;          /* require >= 3 points */
  /* time to event (years) */
  t_event = (event_date - rand_date) / 365.25;
  /* site indicators for procedures without CLASS (PROC REG / MIANALYZE) */
  site_B = (site = 'B'); site_C = (site = 'C'); site_D = (site = 'D'); site_E = (site = 'E');
  label itt = 'ITT population' mitt = 'Modified ITT' pp = 'Per-protocol'
        dpa12 = '12-mo change in MVPA (min/wk)' dsbp12 = '12-mo change in SBP (mmHg)'
        slope_ols = 'Individual OLS composite slope (SD/yr)'
        t_event = 'Years to MCI/dementia or censoring' pa0 = 'Baseline MVPA (min/wk)';
  drop pa_m0 pa_m12 sbp_m0 sbp_m12;
run;

/* per-protocol flag onto visit-level data */
proc sql;
  create table adcog_flags as
  select c.*, s.pp, s.mitt, s.site_B, s.site_C, s.site_D, s.site_E
  from derived.adcog as c left join derived.adsl as s on c.pid = s.pid
  order by c.pid, c.visit_month;
quit;

data derived.adcog;
  set adcog_flags;
run;

title "Analysis populations";
proc freq data=derived.adsl;
  tables trt*(itt mitt pp) / nocol nopercent;
  format trt trtf.;
run;
title;

/*--------------------------------------------------------------------------
  4. Export for the R replication (R/analysis_mirror.R)
--------------------------------------------------------------------------*/
/* PROC EXPORT writes formatted values, so strip the arm format first */
data _x_adcog; set derived.adcog; format trt 1.; run;
data _x_adsl;  set derived.adsl;  format trt 1.; run;
proc export data=_x_adcog outfile="&root/data/derived/adcog.csv" dbms=csv replace; run;
proc export data=_x_adsl  outfile="&root/data/derived/adsl.csv"  dbms=csv replace; run;
