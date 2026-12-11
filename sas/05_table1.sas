/*============================================================================
  Program : 05_table1.sas
  Purpose : Table 1 - baseline characteristics by randomized arm (ITT).
            No p-values (randomized comparison; CONSORT guidance).
  Output  : output/table1.rtf, derived.table1
============================================================================*/

%macro t1_cont(var=, label=, dec=1, order=);
  proc means data=t1in noprint nway;
    class trt; var &var;
    output out=_c mean=mean std=sd n=n;
  run;
  proc means data=t1in noprint;
    var &var;
    output out=_ca mean=mean std=sd n=n;
  run;
  data _c; set _c _ca(in=_all); if _all then trt = 9; run;
  data _r&order;
    length characteristic $60 level $25 stat $30;
    set _c;
    if abs(mean) < 0.5 * 10**(-&dec) then mean = 0;   /* avoid "-0.00" */
    characteristic = "&label, mean (SD)"; level = '';
    stat = cats(put(mean, 8.&dec)) || ' (' || cats(put(sd, 8.&dec)) || ')';
    order = &order; keep characteristic level stat trt order;
  run;
%mend;

%macro t1_cat(var=, label=, order=, fmt=);
  proc freq data=t1in noprint;
    tables trt*&var / out=_f outpct;
  run;
  proc freq data=t1in noprint;
    tables &var / out=_fa;
  run;
  data _f; set _f(rename=(pct_row=pct)) _fa(in=_all rename=(percent=pct)); if _all then trt = 9; run;
  data _r&order;
    length characteristic $60 level $25 stat $30;
    set _f;
    where not missing(&var);
    characteristic = "&label, n (%)";
    %if %length(&fmt) %then %do; level = put(&var, &fmt); %end;
    %else %do; level = cats(&var); %end;
    stat = cats(count) || ' (' || cats(put(pct, 5.1)) || ')';
    order = &order; keep characteristic level stat trt order;
  run;
%mend;

data t1in;
  set derived.adsl;
  format trt 1.;     /* unformatted so TRANSPOSE builds arm1/arm0/arm9 */
run;

%t1_cont(var=age,       label=Age (years),          order=1)
%t1_cat (var=female,    label=Female,               order=2, fmt=yesnof.)
%t1_cat (var=race_eth,  label=Race/ethnicity,       order=3)
%t1_cont(var=educ_yrs,  label=Education (years),    order=4)
%t1_cat (var=apoe4,     label=APOE e4 carrier,      order=5, fmt=yesnof.)
%t1_cat (var=htn,       label=Hypertension,         order=6, fmt=yesnof.)
%t1_cat (var=diabetes,  label=Diabetes,             order=7, fmt=yesnof.)
%t1_cont(var=bmi,       label=BMI (kg/m2),          order=8)
%t1_cont(var=pa0,       label=MVPA (min/week),      order=9, dec=0)

/* baseline composite and SBP from visit data */
data t1in;
  merge derived.adsl(keep=pid trt)
        derived.adcog(where=(visit_month = 0) keep=pid visit_month comp sbp);
  by pid;
  format trt 1.;
run;
%t1_cont(var=sbp,  label=Systolic BP (mmHg),               order=10, dec=0)
%t1_cont(var=comp, label=Global cognitive composite (z),  order=11, dec=2)

data t1long;
  set _r1-_r11;
run;

proc sort data=t1long; by order characteristic level trt; run;
proc transpose data=t1long out=derived.table1(drop=_name_) prefix=arm;
  by order characteristic level; id trt; var stat;
run;

proc sql noprint;
  select count(*) into :n1 trimmed from derived.adsl where trt = 1;
  select count(*) into :n0 trimmed from derived.adsl where trt = 0;
  select count(*) into :nall trimmed from derived.adsl;
quit;

ods rtf file="&out/table1.rtf" style=journal bodytitle;
title "Table 1. Baseline characteristics by randomized arm (ITT)";
proc report data=derived.table1 nowd split='|' style(report)={width=100%};
  column order characteristic level arm1 arm0 arm9;
  define order / order noprint;
  define characteristic / order 'Characteristic' style(column)={width=35%};
  define level / display ' ';
  define arm1 / display "Structured|(N=&n1)";
  define arm0 / display "Self-guided|(N=&n0)";
  define arm9 / display "Total|(N=&nall)";
run;
title;
ods rtf close;
