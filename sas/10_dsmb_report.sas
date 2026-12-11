/*============================================================================
  Program : 10_dsmb_report.sas
  Purpose : Data and Safety Monitoring Board report (SAP section 7)
            OPEN session  : pooled recruitment, retention, data quality
            CLOSED session: safety by arm (AEs, SAEs, rates per 100 PY)
  Output  : output/DSMB_report.rtf
============================================================================*/

options orientation=portrait;
ods rtf file="&out/DSMB_report.rtf" style=journal startpage=yes bodytitle;
ods noproctitle;

/*==================================== OPEN ================================*/
title  "BRAIN-LIFE (simulated) - DSMB Report";
title2 "OPEN SESSION (pooled across arms)";

title3 "O1. Enrollment by site";
proc freq data=derived.adsl;
  tables site / nocum;
run;

data enroll;
  set derived.adsl;
  enroll_month = intnx('month', rand_date, 0, 'b');
  format enroll_month monyy7.;
run;
proc freq data=enroll noprint;
  tables enroll_month / out=enr;
run;
data enr;
  set enr;
  cum + count;
run;

title3 "O2. Cumulative enrollment";
proc sgplot data=enr;
  step x=enroll_month y=cum / lineattrs=(thickness=2);
  xaxis label='Month' type=time;
  yaxis label='Participants randomized (cumulative)';
run;

title3 "O3. Visit completion by site (participants with a visit record)";
proc freq data=derived.visits;
  tables site * visit_month / norow nocol nopercent;
run;

title3 "O4. Data quality summary";
proc print data=derived.qc_summary noobs label; run;

/*=================================== CLOSED ===============================*/
title2 "CLOSED SESSION (by randomized arm) - CONFIDENTIAL";

/* person-years of follow-up per arm (randomization to last contact) */
proc sql;
  create table py as
  select trt, count(*) as n, sum(t_event) as py
  from derived.adsl group by trt;

  create table ae_arm as
  select a.*, s.trt
  from derived.ae as a inner join derived.adsl as s on a.pid = s.pid;

  create table ae_subj as
  select s.trt,
         count(distinct a.pid)                                   as n_any_ae,
         count(distinct case when a.serious = 1 then a.pid end)  as n_any_sae,
         count(distinct case when a.related = 1 then a.pid end)  as n_any_related
  from derived.adsl as s left join derived.ae as a on s.pid = a.pid
  group by s.trt;

  create table c1 as
  select put(p.trt, trtf.) as arm, p.n,
         a.n_any_ae,      100 * a.n_any_ae / p.n      as pct_ae      format=5.1,
         a.n_any_sae,     100 * a.n_any_sae / p.n     as pct_sae     format=5.1,
         a.n_any_related, 100 * a.n_any_related / p.n as pct_related format=5.1
  from py as p inner join ae_subj as a on p.trt = a.trt;

  create table c2 as
  select e.ae_type, put(e.trt, trtf.) as arm,
         count(*) as n_events,
         sum(e.serious) as n_serious,
         100 * count(*) / p.py as rate_per_100py format=6.1
  from ae_arm as e inner join py as p on e.trt = p.trt
  group by e.ae_type, e.trt, p.py
  order by e.ae_type, e.trt;
quit;

title3 "C1. Participants with at least one adverse event";
proc print data=c1 noobs label;
  label n = 'N randomized' n_any_ae = 'Any AE, n' pct_ae = '%'
        n_any_sae = 'Any SAE, n' pct_sae = '%' n_any_related = 'Related AE, n' pct_related = '%';
run;

title3 "C2. Adverse events by type: counts and rate per 100 person-years";
proc report data=c2 nowd;
  column ae_type arm n_events n_serious rate_per_100py;
  define ae_type / order 'AE type';
  define arm / display 'Arm';
  define n_events / display 'Events';
  define n_serious / display 'Serious';
  define rate_per_100py / display 'Rate per 100 PY';
run;

/* Poisson rate ratio for all AEs (offset = log person-years) */
proc sql;
  create table ae_counts as
  select s.pid, s.trt, s.site, s.t_event, coalesce(count(a.pid), 0) as n_ae
  from derived.adsl as s left join derived.ae as a on s.pid = a.pid
  where s.t_event > 0
  group by s.pid, s.trt, s.site, s.t_event;
quit;
data ae_counts; set ae_counts; log_py = log(t_event); run;

title3 "C3. AE rate ratio, STRUCT vs SG (negative binomial, offset log person-years)";
proc genmod data=ae_counts;
  class site;
  model n_ae = trt site / dist=negbin link=log offset=log_py;
  estimate 'Rate ratio STRUCT vs SG' trt 1 / exp;
run;

title; ods rtf close;
options orientation=landscape;
