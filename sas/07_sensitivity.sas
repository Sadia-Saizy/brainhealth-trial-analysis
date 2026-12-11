/*============================================================================
  Program : 07_sensitivity.sas
  Purpose : Sensitivity and supplementary analyses (SAP 6.2)
            S1 MMRM (categorical time, unstructured R)
            S2 Unadjusted model (site only)
            S3 Per-protocol population
            S4 Two-stage: individual OLS slopes, ANCOVA
            S5 MNAR delta-adjusted multiple imputation (tipping point)
            S6 Pre-specified effect modification
  Output  : output/sensitivity_analyses.html, derived.sensitivity_summary
============================================================================*/

ods html5 path="&out" file="sensitivity_analyses.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Sensitivity and supplementary analyses";

/*--------------------------------------------------------------------------
  S1. MMRM: change from baseline at months 6-24, adjusted for baseline
--------------------------------------------------------------------------*/
data mmrm_in;
  set derived.adcog;
  where visit_month > 0 and not missing(chg) and not missing(comp_bl);
  length trtc $6;
  trtc = ifc(trt = 1, 'STRUCT', 'SG');
run;

title2 "S1. MMRM - treatment difference in change from baseline at each visit";
proc mixed data=mmrm_in method=reml plots=none noclprint;
  class pid site trtc visitc;
  model chg = trtc visitc trtc*visitc comp_bl site age_c female educ_c apoe4 / ddfm=kr;
  repeated visitc / subject=pid type=un;
  lsmeans trtc*visitc / cl;
  /* cells ordered SG06 SG12 SG18 SG24 STRUCT06 STRUCT12 STRUCT18 STRUCT24 */
  lsmestimate trtc*visitc 'MMRM diff at 24 mo' 0 0 0 -1 0 0 0 1 / cl;
  ods output LSMEstimates=s1;
run;

/*--------------------------------------------------------------------------
  S2 / S3. Unadjusted and per-protocol versions of the primary model
--------------------------------------------------------------------------*/
%macro lmm(data=, where=1, covars=site age_c female educ_c apoe4, tag=);
  ods exclude all;
  proc mixed data=&data method=reml plots=none;
    where &where;
    class pid site;
    model comp = time_yrs trt trt*time_yrs &covars / solution cl ddfm=kr;
    random intercept time_yrs / subject=pid type=un;
    ods output SolutionF=_sol;
  run;
  ods exclude none;
  data &tag;
    length analysis $60;
    set _sol;
    where upcase(compress(effect)) in ('TRT*TIME_YRS', 'TIME_YRS*TRT');
    analysis = "&tag";
    keep analysis estimate stderr lower upper probt;
  run;
%mend;

%lmm(data=derived.adcog, tag=Primary)
%lmm(data=derived.adcog, covars=site, tag=S2_Unadjusted)
%lmm(data=derived.adcog, where=%str(pp=1), tag=S3_PerProtocol)

/*--------------------------------------------------------------------------
  S4. Two-stage analysis: ANCOVA of individual OLS slopes (>= 3 visits)
--------------------------------------------------------------------------*/
ods exclude all;
proc glm data=derived.adsl;
  where not missing(slope_ols);
  class site;
  model slope_ols = trt site age_c female educ_c apoe4 / solution clparm;
  ods output ParameterEstimates=_s4;
run;
quit;
ods exclude none;

data S4_TwoStage;
  length analysis $60;
  set _s4;
  where upcase(parameter) = 'TRT';
  analysis = 'S4_TwoStage';
  lower = lowerCL; upper = upperCL;
  keep analysis estimate stderr lower upper probt;
run;

data derived.sensitivity_summary;
  set Primary S2_Unadjusted S3_PerProtocol S4_TwoStage;
  label estimate = 'STRUCT - SG annual slope (SD/yr)';
run;

title2 "S2-S4. Difference in annual composite slope across analysis approaches";
proc print data=derived.sensitivity_summary noobs label;
  format estimate stderr lower upper 8.4 probt pvalue6.4;
run;

title2 "Forest plot: robustness of the primary estimate";
ods graphics / reset=index imagename="Figure3_sensitivity_forest";
proc sgplot data=derived.sensitivity_summary noautolegend;
  scatter y=analysis x=estimate / xerrorlower=lower xerrorupper=upper
          markerattrs=(symbol=squarefilled);
  refline 0 / axis=x lineattrs=(pattern=dash);
  xaxis min=-0.01 label='Difference in annual slope, STRUCT - SG (SD/yr), 95% CI';   /* show the zero line */
  yaxis display=(nolabel) discreteorder=data;
run;

/*--------------------------------------------------------------------------
  S5. MNAR tipping point: delta-adjusted MI for the 24-month composite
      Imputation model: FCS regression within arm-specific structure
      (arm, site indicators, covariates, all visits).
      Analysis: ANCOVA of 24-month change adjusted for baseline.
      Delta (SD units) is subtracted from imputed STRUCT month-24 values.
--------------------------------------------------------------------------*/
proc transpose data=derived.adcog out=comp_w(drop=_name_ _label_) prefix=comp_m;
  by pid; id visit_month; var comp;
run;

data mi_in;
  merge derived.adsl(keep=pid trt site_B site_C site_D site_E age_c female educ_c apoe4)
        comp_w;
  by pid;
  if missing(comp_m0) then delete;    /* baseline required for ANCOVA */
  format trt 1.;                       /* ADJUSTOBS= matches formatted values */
run;

%macro tipping(deltas=0 -0.05 -0.10 -0.15 -0.20, nimpute=50);
  %local i d;
  proc datasets lib=work nolist; delete tip_all; quit;
  %let i = 1;
  %let d = %scan(&deltas, &i, %str( ));
  %do %while(%length(&d) > 0);
    ods exclude all;
    proc mi data=mi_in nimpute=&nimpute seed=%eval(1000 + &i) out=mi_out;
      class trt;
      fcs reg(comp_m6 comp_m12 comp_m18 comp_m24);
      var trt site_B site_C site_D site_E age_c female educ_c apoe4
          comp_m0 comp_m6 comp_m12 comp_m18 comp_m24;
      mnar adjust(comp_m24 / shift=&d adjustobs=(trt='1'));
    run;

    data mi_out;
      set mi_out;
      chg24 = comp_m24 - comp_m0;
    run;

    proc reg data=mi_out outest=mi_est covout noprint;
      model chg24 = trt comp_m0 site_B site_C site_D site_E age_c female educ_c apoe4;
      by _imputation_;
    run;
    quit;

    proc mianalyze data=mi_est;
      modeleffects trt;
      ods output ParameterEstimates=_tp;
    run;
    ods exclude none;

    data _tp;
      set _tp;
      delta = &d;
    run;
    proc append base=tip_all data=_tp force; run;

    %let i = %eval(&i + 1);
    %let d = %scan(&deltas, &i, %str( ));
  %end;
%mend;

%tipping()

data derived.tipping_point;
  set tip_all;
  keep delta estimate stderr lclmean uclmean probt;
  label delta = 'Shift applied to imputed STRUCT month-24 values (SD)'
        estimate = 'STRUCT - SG difference in 24-month change';
run;

title2 "S5. MNAR tipping-point analysis (delta-adjusted multiple imputation, m=50)";
proc print data=derived.tipping_point noobs label;
  format estimate stderr lclmean uclmean 8.4 probt pvalue6.4;
run;

/*--------------------------------------------------------------------------
  S6. Pre-specified effect modification (3-way interaction with time)
--------------------------------------------------------------------------*/
%macro modifier(mod=, label=, covars=age_c female educ_c apoe4);
  ods exclude all;
  proc mixed data=derived.adcog method=reml plots=none;
    class pid site;
    model comp = time_yrs trt trt*time_yrs &mod &mod*time_yrs trt*&mod trt*time_yrs*&mod
                 site &covars / solution ddfm=kr;
    random intercept time_yrs / subject=pid type=un;
    ods output Tests3=_t3;
  run;
  ods exclude none;
  data _em_&mod;
    length modifier $30 effect $40;
    set _t3;
    where countc(effect, '*') = 2;
    modifier = "&label";
    keep modifier effect numdf dendf fvalue probf;
  run;
%mend;

%modifier(mod=apoe4,  label=APOE e4 carrier, covars=age_c female educ_c)
%modifier(mod=female, label=Sex (female),    covars=age_c educ_c apoe4)
%modifier(mod=age70,  label=Age >= 70)
%modifier(mod=htn,    label=Hypertension)

data derived.effect_modification;
  set _em_apoe4 _em_female _em_age70 _em_htn;
run;

title2 "S6. Effect modification of the slope difference (arm x time x modifier)";
proc print data=derived.effect_modification noobs;
  format probf pvalue6.4;
run;

title; ods html5 close;
