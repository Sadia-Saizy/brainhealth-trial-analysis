/*============================================================================
  Program : 04_power.sas
  Purpose : Sample size and power (SAP section 3). Design-stage program: it
            does not use trial outcome data.
            Part A - analytic power for difference in 2-year slopes
            Part B - simulation-based power for the planned mixed model
            Part C - events required for the time-to-event secondary endpoint
  Output  : output/power_analysis.html
============================================================================*/

ods html5 path="&out" file="power_analysis.html" style=htmlblue;
title "BRAIN-LIFE (simulated) - Sample size and power";

/*--------------------------------------------------------------------------
  Part A. Two-stage approximation: compare mean individual slopes
          SD of individual slopes = 0.24 SD/yr (planning assumption)
--------------------------------------------------------------------------*/
title2 "A1. Power with 510 evaluable per arm (600 randomized, 15% attrition)";
proc power;
  twosamplemeans test=diff
    meandiff  = 0.030 0.035 0.040 0.045
    stddev    = 0.24
    npergroup = 510
    alpha     = 0.05
    power     = .;
run;

title2 "A2. Evaluable N per arm for the MCID of 0.045 SD/yr";
proc power;
  twosamplemeans test=diff
    meandiff  = 0.045
    stddev    = 0.24
    npergroup = .
    power     = 0.80 0.85 0.90;
run;

title2 "A3. Power curve";
proc power plotonly;
  twosamplemeans test=diff
    meandiff  = 0.030 0.035 0.040 0.045
    stddev    = 0.24
    npergroup = 300 to 800 by 50
    power     = .;
  plot x=n min=300 max=800;
run;

/*--------------------------------------------------------------------------
  Part B. Simulation-based power for the random-slope mixed model.
          Planning values: intercept SD 0.82, slope SD 0.08, residual SD 0.30,
          visits 0/6/12/18/24 months, ~4% dropout per follow-up visit.
          Runs &nsim replicates (set nsim=100 for a quick check; 500+ final).
--------------------------------------------------------------------------*/
%macro sim_power(tag=, nsim=200, nper=600, diff=0.045, sg_slope=0.06,
                 sd_b0=0.82, sd_b1=0.08, sd_e=0.30, p_drop=0.04, seed=2025);

  data simdat;
    call streaminit(&seed);
    do rep = 1 to &nsim;
      do id = 1 to 2*&nper;
        trt = (id <= &nper);
        b0 = rand('normal', 0, &sd_b0);
        b1 = rand('normal', 0, &sd_b1);
        dropped = 0;
        do visit = 0 to 4;
          t = visit * 0.5;
          if visit > 0 and rand('uniform') < &p_drop then dropped = 1;
          if dropped = 0 then do;
            y = b0 + (&sg_slope + &diff*trt + b1) * t + rand('normal', 0, &sd_e);
            output;
          end;
        end;
      end;
    end;
    keep rep id trt t y;
  run;

  ods exclude all;
  proc mixed data=simdat method=reml plots=none;
    by rep;
    class id;
    model y = t trt trt*t / solution ddfm=bw;
    random intercept t / subject=id type=un;
    ods output SolutionF=_sf ConvergenceStatus=_cs;
  run;
  ods exclude none;

  data _pw;
    set _sf;
    where upcase(compress(effect)) in ('TRT*T', 'T*TRT');
    reject = (probt < 0.05);
  run;

  proc sql;
    create table sim_power_&tag as
    select &nper as n_per_arm, &diff as true_diff, count(*) as n_reps,
           mean(reject) as power format=percent8.1,
           mean(estimate) as mean_estimate format=8.4,
           std(estimate)  as empirical_se  format=8.4,
           mean(stderr)   as mean_model_se format=8.4
    from _pw;
  quit;
%mend sim_power;

/* fast: about 15 seconds per scenario at nsim=500 in SAS OnDemand */
%sim_power(tag=mcid, nsim=500, nper=600, diff=0.045)
%sim_power(tag=small, nsim=500, nper=600, diff=0.035, seed=2026)

title2 "B. Simulation-based power for the planned mixed model (600 randomized per arm)";
data sim_power_results;
  set sim_power_mcid sim_power_small;
run;
proc print data=sim_power_results noobs label; run;

/*--------------------------------------------------------------------------
  Part C. Events required for HR detection (Schoenfeld; 1:1, two-sided 0.05)
          D = 4 (z_{1-a/2} + z_{1-b})^2 / (log HR)^2
--------------------------------------------------------------------------*/
data events_needed;
  za = probit(0.975);
  do hr = 0.65, 0.70, 0.75, 0.80;
    do pw = 0.80, 0.90;
      events = ceil(4 * (za + probit(pw))**2 / (log(hr))**2);
      output;
    end;
  end;
  label hr = 'Hazard ratio' pw = 'Power' events = 'Events required';
  drop za;
run;

data power_at_expected;
  za = probit(0.975);
  do events = 100, 120, 150;
    do hr = 0.70, 0.75;
      power = probnorm(sqrt(events/4) * abs(log(hr)) - za);
      output;
    end;
  end;
  format power percent8.1;
  drop za;
run;

title2 "C1. Events required for the time-to-event endpoint";
proc print data=events_needed noobs label; run;
title2 "C2. Power with the expected number of events (~100-120 in 2 years)";
proc print data=power_at_expected noobs; run;

title; ods html5 close;
