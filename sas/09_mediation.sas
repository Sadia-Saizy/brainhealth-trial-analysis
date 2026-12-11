/*============================================================================
  Program : 09_mediation.sas
  Purpose : Mechanistic analysis (SAP 6.4) - does the intervention improve the
            cognitive trajectory partly by increasing physical activity?
            Exposure : trt (STRUCT=1 vs SG=0), randomized
            Mediator : dpa12 = 12-month change in MVPA (min/week)
            Outcome  : slope_ols = individual annual composite slope
            Counterfactual decomposition with PROC CAUSALMED (SAS/STAT 15.1+)
            plus a product-of-coefficients cross-check.
  Output  : output/mediation_analysis.html, derived.mediation_effects
  Caution : Randomization protects exposure-mediator and exposure-outcome
            paths only. The mediator-outcome path assumes no unmeasured
            confounding given the covariates (stated in the report).
============================================================================*/

ods html5 path="&out" file="mediation_analysis.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Mediation through physical activity";

data med;
  set derived.adsl;
  where not missing(slope_ols) and not missing(dpa12)
        and nmiss(age_c, female, educ_c, apoe4, pa0) = 0;
  format trt 1.;  /* unformatted so REF='0' below matches the control level */
run;

title2 "Analysis sample";
proc means data=med n mean std maxdec=3;
  class trt;
  var dpa12 slope_ols;
run;

/*--------------------------------------------------------------------------
  1. Counterfactual mediation (NDE, NIE, TE, % mediated), bootstrap CIs.
     Primary specification: no exposure-mediator interaction.
--------------------------------------------------------------------------*/
title2 "Causal mediation analysis (PROC CAUSALMED), 1,000 bootstrap samples";
proc causalmed data=med decomp;
  class trt site;                      /* trt in CLASS => binary treatment */
  model slope_ols = trt dpa12;
  mediator dpa12 = trt(ref='0');       /* SG (0) = control, STRUCT (1) = treatment */
  covar age_c female educ_c apoe4 pa0 site;
  bootstrap nboot=1000 seed=20251209;          /* percentile bootstrap CIs */
  ods output EffectSummary=derived.mediation_effects;
run;

/* Sensitivity: allow exposure-mediator interaction */
title2 "Sensitivity: exposure-mediator interaction allowed";
proc causalmed data=med;
  class trt site;
  model slope_ols = trt | dpa12;
  mediator dpa12 = trt(ref='0');
  covar age_c female educ_c apoe4 pa0 site;
  bootstrap nboot=1000 seed=20251210;
run;

/*--------------------------------------------------------------------------
  2. Cross-check: product of coefficients (a x b) from two regressions
--------------------------------------------------------------------------*/
title2 "Cross-check: a path (trt -> dpa12) and b path (dpa12 -> slope | trt)";
proc glm data=med;
  class site;
  model dpa12 = trt age_c female educ_c apoe4 pa0 site / solution;
  ods output ParameterEstimates=_a;
run;
quit;
proc glm data=med;
  class site;
  model slope_ols = trt dpa12 age_c female educ_c apoe4 pa0 site / solution;
  ods output ParameterEstimates=_b;
run;
quit;

/* pull the three coefficients into macro variables */
data _null_;
  set _a;
  if strip(parameter) = 'trt' then call symputx('a_path', estimate);
run;
data _null_;
  set _b;
  if strip(parameter) = 'dpa12' then call symputx('b_path', estimate);
  if strip(parameter) = 'trt'   then call symputx('direct', estimate);
run;

data prod_coef;
  a_path   = &a_path;
  b_path   = &b_path;
  direct   = &direct;
  indirect = a_path * b_path;
  total    = direct + indirect;
  prop_mediated = indirect / total;
run;

title2 "Product-of-coefficients estimates (compare with CAUSALMED NIE/NDE)";
proc print data=prod_coef noobs;
  format a_path 8.2 b_path 10.6 direct indirect total 8.4 prop_mediated percent8.1;
run;

/* True values from data/validation/true_parameters.json (composite scale):
   direct = 0.0264, indirect = 0.0078, total = 0.0342, proportion = 22.9%.
   Note: measurement error in the observed mediator attenuates the b path,
   so the estimated indirect effect is expected to be somewhat smaller.      */

title; ods html5 close;
