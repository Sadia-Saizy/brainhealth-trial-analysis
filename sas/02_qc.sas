/*============================================================================
  Program : 02_qc.sas
  Purpose : Data quality control before analysis (SAP section 5).
            - exact and conflicting duplicate visit records
            - orphan records (visit without baseline)
            - range / plausibility checks (failed values set to missing, logged)
            - visit-window deviations (flagged, not removed)
            - missingness and completion by site, arm, visit
  Inputs  : derived.base_raw, derived.visits_raw
  Outputs : derived.base, derived.visits (clean), derived.qc_log,
            derived.qc_summary, output/qc_report.html
============================================================================*/

ods html5 path="&out" file="qc_report.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Data Quality Control Report";

%let keyvars = pid visit_month visit_date mem_recall trails_b_sec dsst cat_fluency
               sbp pa_min_wk glucose_mgdl weight_kg;

/*--------------------------------------------------------------------------
  1. Exact duplicates: identical on every data field
--------------------------------------------------------------------------*/
proc sort data=derived.visits_raw out=v_sorted;
  by &keyvars rec_seq;
run;

data v_nodup qc_exact_dups;
  set v_sorted;
  by &keyvars;
  if first.weight_kg then output v_nodup;
  else output qc_exact_dups;
run;

/*--------------------------------------------------------------------------
  2. Conflicting duplicates: same pid + visit, different values.
     Keep the first record in export order; list all for site query.
--------------------------------------------------------------------------*/
proc sort data=v_nodup; by pid visit_month rec_seq; run;

data v_dedup qc_conflicts;
  set v_nodup;
  by pid visit_month;
  if first.visit_month then output v_dedup;
  if not (first.visit_month and last.visit_month) then output qc_conflicts;
run;

title2 "1. Conflicting duplicate visit records (first record in export order retained)";
proc print data=qc_conflicts noobs; var pid site visit_month visit_date rec_seq dsst mem_recall; run;

/*--------------------------------------------------------------------------
  3. Orphans: visit records with no baseline record (and vice versa)
--------------------------------------------------------------------------*/
proc sql noprint;
  create table qc_orphans as
  select distinct v.pid, v.site from v_dedup as v
  where v.pid not in (select pid from derived.base_raw);

  create table qc_no_visits as
  select b.pid, b.site from derived.base_raw as b
  where b.pid not in (select pid from v_dedup);
quit;

/*--------------------------------------------------------------------------
  4. Range checks (visits). Out-of-range -> missing + log entry
--------------------------------------------------------------------------*/
data visits_rc(drop=_k variable orig_value rule)
     qc_range(keep=pid site visit_month variable orig_value rule);
  set v_dedup;
  length variable $32 rule $40;
  array v{8}  mem_recall trails_b_sec dsst cat_fluency sbp pa_min_wk glucose_mgdl weight_kg;
  array lo{8} _temporary_ ( 0  15   0  0  60    0  40  35);
  array hi{8} _temporary_ (30 300 135 60 250 2000 500 250);
  do _k = 1 to 8;
    if not missing(v{_k}) and (v{_k} < lo{_k} or v{_k} > hi{_k}) then do;
      variable   = vname(v{_k});
      orig_value = v{_k};
      rule       = catx(' ', 'Outside', lo{_k}, 'to', hi{_k});
      output qc_range;
      v{_k} = .;
    end;
  end;
  output visits_rc;
run;

title2 "2. Values failing range checks (set to missing)";
proc print data=qc_range noobs; run;

/*--------------------------------------------------------------------------
  5. Baseline checks: age eligibility, missing key covariates
--------------------------------------------------------------------------*/
data derived.base(drop=issue) qc_base(keep=pid site issue);
  set derived.base_raw;
  length issue $60;
  if not (60 <= age <= 79) then do; issue = 'Age outside eligibility 60-79'; output qc_base; end;
  if missing(educ_yrs) then do; issue = 'Missing education'; output qc_base; end;
  if missing(apoe4)    then do; issue = 'Missing APOE4 status'; output qc_base; end;
  if missing(arm)      then do; issue = 'Missing randomization arm'; output qc_base; end;
  output derived.base;
run;

title2 "3. Baseline issues for site query";
proc print data=qc_base noobs; run;

/*--------------------------------------------------------------------------
  6. Visit windows: actual vs scheduled date (rand_date + month x 30.4375)
--------------------------------------------------------------------------*/
proc sql;
  create table visits_w as
  select v.*, b.rand_date, b.arm, b.trt,
         v.visit_date - (b.rand_date + round(v.visit_month * 30.4375)) as days_from_target
  from visits_rc as v inner join derived.base as b on v.pid = b.pid
  order by v.pid, v.visit_month;
quit;

data derived.visits;
  set visits_w;
  oow = (abs(days_from_target) > &visit_window);
  label oow = 'Visit outside +/- window (1=yes)'
        days_from_target = 'Days from scheduled visit date';
run;

title2 "4. Visits outside the +/- &visit_window day window (kept for ITT; excluded from per-protocol)";
proc print data=derived.visits(where=(oow = 1)) noobs;
  var pid site arm visit_month rand_date visit_date days_from_target;
run;

/*--------------------------------------------------------------------------
  7. QC summary table (compare with data/validation/true_parameters.json)
--------------------------------------------------------------------------*/
proc sql noprint;
  select count(*) into :n_exact    trimmed from qc_exact_dups;
  select count(*) into :n_conf     trimmed from qc_conflicts;
  select count(*) into :n_confpair trimmed from (select distinct pid, visit_month from qc_conflicts);
  select count(*) into :n_range    trimmed from qc_range;
  select count(*) into :n_orphan   trimmed from qc_orphans;
  select count(*) into :n_novis    trimmed from qc_no_visits;
  select count(*) into :n_oow      trimmed from derived.visits where oow = 1;
  select count(*) into :n_basei    trimmed from qc_base;
  select count(*) into :n_clean    trimmed from derived.visits;
quit;

data derived.qc_summary;
  length check $60;
  check = 'Exact duplicate visit rows removed';          n = &n_exact;    output;
  check = 'Conflicting duplicates (pid-visit pairs)';    n = &n_confpair; output;
  check = 'Values failing range checks (set missing)';   n = &n_range;    output;
  check = 'Orphan visit records (no baseline)';          n = &n_orphan;   output;
  check = 'Randomized with no visit records';            n = &n_novis;    output;
  check = 'Visits outside window (flagged)';             n = &n_oow;      output;
  check = 'Baseline issues (missing covariates etc.)';   n = &n_basei;    output;
  check = 'Clean visit records for analysis';            n = &n_clean;    output;
run;

title2 "5. QC summary";
proc print data=derived.qc_summary noobs label; run;

data derived.qc_log;
  length source $25 variable $32 rule $60;
  set qc_range(in=a) qc_conflicts(in=b keep=pid site visit_month) qc_base(in=c rename=(issue=rule));
  if a then source = 'Range check';
  else if b then do; source = 'Conflicting duplicate'; rule = 'Same pid/visit, different values'; end;
  else if c then source = 'Baseline';
run;

/*--------------------------------------------------------------------------
  8. Completeness: visit completion by arm, composite inputs by site
--------------------------------------------------------------------------*/
title2 "6. Visit completion by arm (n participants with a visit record)";
proc freq data=derived.visits;
  tables visit_month * trt / norow nopercent nocol;
  format trt trtf.;
run;

title2 "7. Missing cognitive test values by site";
proc means data=derived.visits n nmiss maxdec=0;
  class site;
  var mem_recall trails_b_sec dsst cat_fluency;
run;

title2 "8. Cross-site distribution check (baseline visit)";
proc means data=derived.visits(where=(visit_month = 0)) mean std min max maxdec=1;
  class site;
  var mem_recall trails_b_sec dsst cat_fluency sbp glucose_mgdl weight_kg pa_min_wk;
run;

title; ods html5 close;
