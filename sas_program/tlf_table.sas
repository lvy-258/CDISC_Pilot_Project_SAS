/*=============================================================
Program : tlf_table.sas
Purpose : Generate Table 1 baseline demographics for safety population
Input   : output/adsl.sas7bdat
Output  : output/t1_cat.sas7bdat output/t1_cont.sas7bdat
Note    : Uses ADSL-derived AGEGR1 and TRT01P. No derivations are repeated here.
          Denominators include randomized subjects in the safety population (N=254).
=============================================================*/
options nodate nonumber nocenter ls=120 ps=60;

/* project_root is defined by run_all.sas */
%let output_dir   = &project_root.\output;

libname out "&output_dir";

proc format;
    value $sexfmt
        "M" = "Male"
        "F" = "Female";
    value $agegrpfmt
        "<65"   = "<65 years"
        "65-74" = "65-74 years"
        ">=75"  = ">=75 years";
run;

data adsl_t1;
    set out.adsl;
    where SAFFL = "Y";
    format SEX $sexfmt. AGEGR1 $agegrpfmt.;
run;

/* Categorical variables: n and column percentage within each treatment column. */
proc tabulate data=adsl_t1 out=out.t1_cat;
    class TRT01P SEX AGEGR1;
    table
        (SEX all="Total Sex")
        (AGEGR1 all="Total Age Group"),
        TRT01P="Treatment Group" * (n*f=3.0 colpctn*f=5.1)
        all="Overall" * (n*f=3.0 colpctn*f=5.1)
        / box=[label="Parameter"] misstext="--";
run;

/* Continuous variable: mean and standard deviation. */
proc tabulate data=adsl_t1 out=out.t1_cont;
    class TRT01P;
    var AGE;
    table
        AGE="Age (Years)" * (mean="Mean"*f=6.1 std="SD"*f=6.1),
        TRT01P="Treatment Group"
        all="Overall"
        / box=[label="Parameter"] misstext="--";
run;

title "Table 1.1 Baseline Demographics - Categorical";
proc print data=out.t1_cat noobs label;
run;
title;

title "Table 1.1 Baseline Demographics - Continuous";
proc print data=out.t1_cont noobs label;
run;
title;
