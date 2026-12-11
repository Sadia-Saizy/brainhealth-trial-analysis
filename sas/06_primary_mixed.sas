/*============================================================================
  Program : 06_primary_mixed.sas
  Purpose : Primary analysis (SAP 6.1) - linear mixed model for the global
            composite with random intercept and slope; secondary domain
            outcomes with Holm adjustment (SAP 2, 6.5); figure of observed
            change by arm; comparison with the simulation's true values.
  Output  : output/primary_analysis.html, derived.primary_est
============================================================================*/

ods html5 path="&out" file="primary_analysis.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Primary analysis: global cognitive composite";

/*--------------------------------------------------------------------------
  1. Primary model (ITT, all available visits, MAR)
     trt is numeric 0/1, so trt*time_yrs = difference in annual slope
--------------------------------------------------------------------------*/
title2 "Linear mixed model: random intercept and slope, unstructured G, REML, Kenward-Roger df";
proc mixed data=derived.adcog method=reml covtest plots=none noclprint;
  class pid site;
  model comp = time_yrs trt trt*time_yrs site age_c female educ_c apoe4
        / solution cl ddfm=kr;
  random intercept time_yrs / subject=pid type=un gcorr;
  /* Slope SG = annual change, SG arm; Slope STRUCT = annual change, STRUCT arm;
     Slope diff = primary estimand (STRUCT - SG annual slope);
     Diff 24 mo = difference in mean CHANGE from baseline at 24 months (randomized arms
                  are balanced at baseline, so the baseline term is excluded)        */
  estimate 'Slope SG'      time_yrs 1                             / cl;
  estimate 'Slope STRUCT'  time_yrs 1 trt*time_yrs 1 / cl;
  estimate 'Slope diff'    trt*time_yrs 1           / cl;
  estimate 'Diff 24 mo'    trt*time_yrs 2           / cl;   /* difference in change from baseline */
  ods output SolutionF=derived.primary_solution Estimates=derived.primary_est
             CovParms=derived.primary_covparms FitStatistics=primary_fit;
run;

/* Residual diagnostics */
title2 "Model diagnostics (conditional residuals)";
proc mixed data=derived.adcog method=reml plots(maxpoints=none only)=residualpanel noclprint;
  class pid site;
  model comp = time_yrs trt trt*time_yrs site age_c female educ_c apoe4 / ddfm=kr;
  random intercept time_yrs / subject=pid type=un;
run;

/*--------------------------------------------------------------------------
  2. Figure: observed mean change from baseline (95% CI) by arm and visit
--------------------------------------------------------------------------*/
proc means data=derived.adcog noprint nway;
  class trt visit_month;
  var chg;
  output out=chg_means mean=mean lclm=lcl uclm=ucl n=n;
run;

data chg_means;
  set chg_means;
  /* small horizontal offset so the CIs do not overlap */
  xpos = visit_month + ifn(trt = 1, 0.3, -0.3);
  format trt trtf.;
run;

title2 "Observed mean change in global composite from baseline (95% CI)";
ods graphics / reset=index imagename="Figure1_cognitive_change";
proc sgplot data=chg_means noautolegend;
  scatter x=xpos y=mean / group=trt yerrorlower=lcl yerrorupper=ucl
          markerattrs=(symbol=circlefilled size=9) name='p';
  series  x=xpos y=mean / group=trt lineattrs=(thickness=2);
  refline 0 / axis=y lineattrs=(pattern=dot);
  xaxis values=(0 6 12 18 24) valueshint min=-1 max=25 label='Months since randomization';
  yaxis label='Change in composite (baseline SD units)';
  keylegend 'p' / title='' location=inside position=topleft;
run;

/*--------------------------------------------------------------------------
  3. Secondary: cognitive domains, Holm-adjusted p-values
--------------------------------------------------------------------------*/
%macro domain(y=, label=);
  ods exclude all;
  proc mixed data=derived.adcog method=reml plots=none;
    class pid site;
    model &y = time_yrs trt trt*time_yrs site age_c female educ_c apoe4
          / solution cl ddfm=kr;
    random intercept time_yrs / subject=pid type=un;
    ods output SolutionF=_s;
  run;
  ods exclude none;
  data _d_&y;
    length outcome $40;
    set _s;
    where upcase(compress(effect)) in ('TRT*TIME_YRS', 'TIME_YRS*TRT');
    outcome = "&label";
    raw_p = probt;
    keep outcome estimate stderr lower upper raw_p;
  run;
%mend;

%domain(y=z_memory, label=Memory)
%domain(y=z_exec,   label=Executive function)
%domain(y=z_speed,  label=Processing speed)
%domain(y=z_lang,   label=Language)

data domains;
  set _d_z_memory _d_z_exec _d_z_speed _d_z_lang;
run;

proc multtest inpvalues(raw_p)=domains holm out=derived.domain_results noprint;
run;

title2 "Secondary: difference in annual slope (STRUCT - SG) by cognitive domain, Holm-adjusted";
proc print data=derived.domain_results noobs label;
  var outcome estimate stderr lower upper raw_p stpbon_p;
  label estimate = 'Slope difference (SD/yr)' lower = 'Lower 95% CL' upper = 'Upper 95% CL'
        raw_p = 'Raw p' stpbon_p = 'Holm-adjusted p';
  format estimate stderr lower upper 8.4 raw_p stpbon_p pvalue6.4;
run;

/*--------------------------------------------------------------------------
  4. Validation against the simulation truth (data/validation/true_parameters.json)
     Values on the composite scale; a correct pipeline should produce 95% CIs
     that usually contain them.
--------------------------------------------------------------------------*/
data truth;
  length label $20;
  label = 'Slope SG';    truth = 0.0586; output;
  label = 'Slope diff';  truth = 0.0342; output;
  label = 'Diff 24 mo';  truth = 0.0684; output;
run;

proc sql;
  create table derived.primary_vs_truth as
  select e.label, e.estimate, e.lower, e.upper, t.truth,
         (e.lower <= t.truth <= e.upper) as ci_covers_truth
  from derived.primary_est as e inner join truth as t on e.label = t.label;
quit;

title2 "Pipeline validation: estimates vs. true data-generating values";
proc print data=derived.primary_vs_truth noobs;
  format estimate lower upper truth 8.4;
run;

title; ods html5 close;
