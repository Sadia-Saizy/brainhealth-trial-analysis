/*============================================================================
  Program : 00_setup.sas
  Project : BRAIN-LIFE simulated multisite lifestyle-intervention trial
  Purpose : Paths, libraries, formats, global options. Run first.
  Author  : Sadia Saizy, MPH
============================================================================*/

/* >>> EDIT THIS LINE to the folder where you cloned/uploaded the repository.
       SAS OnDemand for Academics example: /home/u12345678/brainhealth-trial-analysis
       Windows example                    : C:/projects/brainhealth-trial-analysis   */
%let root = /home/uXXXXXXXX/brainhealth-trial-analysis;

%let raw = &root/data/raw;
%let out = &root/output;

/* create output folders if they do not exist */
options dlcreatedir;
libname derived "&root/data/derived";
libname _mk "&out";
libname _mk clear;

options mprint nomlogic nofmterr validvarname=v7 nodate nonumber orientation=landscape;
ods graphics on / reset imagefmt=png width=7in height=4.5in;

proc format;
  value trtf    1 = 'Structured (STRUCT)'  0 = 'Self-guided (SG)';
  value yesnof  1 = 'Yes'  0 = 'No';
  value sexf    1 = 'Female' 0 = 'Male';
run;

/* Global analysis constants (documented in docs/SAP.md) */
%let visit_window = 45;   /* +/- days allowed around scheduled visit      */
%let min_tests    = 3;    /* tests required to compute the composite      */
