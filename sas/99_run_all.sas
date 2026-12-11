/*============================================================================
  Program : 99_run_all.sas
  Purpose : Run the full pipeline in order. Edit &root in 00_setup.sas first,
            then submit this file (set the path below to the sas/ folder).
  Runtime : about 15-30 min in SAS OnDemand for Academics, mostly from the
            simulation-based power (04) and multiple imputation (07).
============================================================================*/
%let sasdir = /home/uXXXXXXXX/brainhealth-trial-analysis/sas;   /* EDIT */

%include "&sasdir/00_setup.sas";
%include "&sasdir/01_import_harmonize.sas";
%include "&sasdir/02_qc.sas";
%include "&sasdir/03_derive.sas";
%include "&sasdir/04_power.sas";
%include "&sasdir/05_table1.sas";
%include "&sasdir/06_primary_mixed.sas";
%include "&sasdir/07_sensitivity.sas";
%include "&sasdir/08_survival.sas";
%include "&sasdir/09_mediation.sas";
%include "&sasdir/10_dsmb_report.sas";
