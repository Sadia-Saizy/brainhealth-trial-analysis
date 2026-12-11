/*============================================================================
  Program : 08_survival.sas
  Purpose : Secondary endpoint - time to adjudicated incident MCI/dementia
            (SAP 6.3): Kaplan-Meier, stratified log-rank, Cox PH model
            stratified by site, proportional-hazards checks.
  Output  : output/survival_analysis.html, derived.cox_results
============================================================================*/

ods html5 path="&out" file="survival_analysis.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Time to incident MCI or dementia";

data surv;
  set derived.adsl;
  where t_event > 0;          /* excludes participants with no follow-up */
run;

title2 "Events and person-years by arm";
proc sql;
  select put(trt, trtf.) as arm, count(*) as n, sum(event) as events,
         sum(t_event) as person_years format=8.1,
         100 * sum(event) / sum(t_event) as rate_per_100py format=8.2
  from surv group by trt;
quit;

/* 1. Kaplan-Meier cumulative incidence and unstratified log-rank */
title2 "Kaplan-Meier cumulative incidence by arm";
ods graphics / reset=index imagename="KM_default";
proc lifetest data=surv plots=survival(failure atrisk=0 to 2.5 by 0.5 cl test)
              timelist=1 2;
  time t_event * event(0);
  strata trt / test=logrank;
  format trt trtf.;
run;

/* 1b. Publication figure: cumulative incidence with a readable y-axis and
       number at risk. The default LIFETEST plot uses a 0-1 y-axis, which
       flattens curves that only reach about 0.12.                          */
ods select none;
proc lifetest data=surv outsurv=km_est;            /* full step function */
  time t_event * event(0);
  strata trt;
run;
ods select all;

data km_plot;
  set km_est;
  where not missing(survival);
  failure = 1 - survival;
  f_lcl   = 1 - sdf_ucl;
  f_ucl   = 1 - sdf_lcl;
  format trt trtf.;
run;

/* number at risk at 0, 0.5, 1, 1.5, 2 years */
data _tpts;
  do tpt = 0 to 2 by 0.5; output; end;
run;
proc sql;
  create table _risk as
  select a.tpt, s.trt format=trtf., sum(s.t_event >= a.tpt) as n_risk
  from _tpts as a, surv as s
  group by a.tpt, s.trt;
quit;

data km_fig;
  set km_plot _risk;
run;

title2 "Cumulative incidence of MCI or dementia by arm (95% CI)";
ods graphics / reset=index imagename="Figure2_cumulative_incidence";
proc sgplot data=km_fig;
  band x=t_event lower=f_lcl upper=f_ucl / group=trt type=step transparency=0.75;
  step x=t_event y=failure / group=trt lineattrs=(thickness=2) name='km';
  xaxistable n_risk / x=tpt class=trt colorgroup=trt title='Number at risk';
  xaxis values=(0 0.5 1 1.5 2) min=0 max=2.2 label='Years since randomization';
  yaxis min=0 max=0.2 values=(0 to 0.2 by 0.05) label='Cumulative incidence';
  keylegend 'km' / title='' location=inside position=topleft;
run;

/* 2. Log-rank stratified by site (randomization stratum) */
title2 "Log-rank test stratified by site";
proc lifetest data=surv notable plots=none;
  time t_event * event(0);
  strata site / group=trt test=logrank;
run;

/* 3. Cox model stratified by site, adjusted for prognostic covariates */
title2 "Cox proportional hazards model (stratified by site)";
proc phreg data=surv;
  model t_event * event(0) = trt age_c female educ_c apoe4 / risklimits ties=efron;
  strata site;
  ods output ParameterEstimates=derived.cox_results;
  output out=sch ressch=sch_trt sch_age sch_female sch_educ sch_apoe4;
run;

/* 4a. PH check: time-dependent interaction trt x log(t) */
title2 "Proportional hazards check: trt x log(time) interaction";
proc phreg data=surv;
  model t_event * event(0) = trt trt_logt age_c female educ_c apoe4 / ties=efron;
  trt_logt = trt * log(t_event);
  strata site;
run;

/* 4b. PH check: Schoenfeld residuals for arm versus time */
title2 "Schoenfeld residuals for arm (flat LOESS line supports PH)";
proc sgplot data=sch(where=(event = 1));
  scatter x=t_event y=sch_trt / markerattrs=(size=5) transparency=0.4;
  loess   x=t_event y=sch_trt / nomarkers lineattrs=(thickness=2);
  refline 0 / axis=y;
  xaxis label='Years since randomization';
  yaxis label='Schoenfeld residual (arm)';
run;

title2 "Hazard ratios (95% CI)";
proc print data=derived.cox_results noobs;
  var parameter estimate stderr probchisq hazardratio hrlowercl hruppercl;
  format probchisq pvalue6.4 hazardratio hrlowercl hruppercl 6.2;
run;

title; ods html5 close;
