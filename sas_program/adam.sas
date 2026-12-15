/*=============================================================
Program : adam.sas
Purpose : Create simplified ADaM ADSL and ADLB from SDTM XPT
Input   : raw_data/dm.xpt raw_data/lb.xpt
Output  : output/adsl.sas7bdat output/adlb.sas7bdat
Note    : ADSL keeps the randomized safety population (N=254):
          DM.ARM = "Screen Failure" is excluded.
          TRT01P/TRT01PN = planned treatment from DM.ARM/ARMCD.
          TRT01A/TRT01AN = actual treatment from DM.ACTARM/ACTARMCD.
=============================================================*/
options nodate nonumber nocenter ls=120 ps=60;

/* project_root is defined by run_all.sas */
%let raw_dir      = &project_root.\raw_data;
%let output_dir   = &project_root.\output;

libname src_dm xport "&raw_dir.\dm.xpt";
libname src_lb xport "&raw_dir.\lb.xpt";
libname out "&output_dir";

proc datasets library=work nolist;
    delete adsl adlb adlb_tmp dm_raw;
run;
quit;

/* ---------- 1. Read source domains ---------- */
data work.dm_raw;
    set src_dm.dm;
    USUBJID = strip(USUBJID);
run;

data work.lb_raw;
    set src_lb.lb;
    USUBJID = strip(USUBJID);
run;

/* ---------- 2. Build ADSL ---------- */
data work.adsl;
    set work.dm_raw;
    where upcase(strip(ARM)) ne "SCREEN FAILURE";

    length TRT01P $40 TRT01A $40 AGEGR1 $20;
    TRT01P = strip(ARM);
    TRT01A = strip(ACTARM);

    if upcase(strip(ARMCD)) = "PBO" then TRT01PN = 1;
    else if upcase(strip(ARMCD)) = "XAN_LO" then TRT01PN = 2;
    else if upcase(strip(ARMCD)) = "XAN_HI" then TRT01PN = 3;

    if upcase(strip(ACTARMCD)) = "PBO" then TRT01AN = 1;
    else if upcase(strip(ACTARMCD)) = "XAN_LO" then TRT01AN = 2;
    else if upcase(strip(ACTARMCD)) = "XAN_HI" then TRT01AN = 3;

    if not missing(AGE) then do;
        if AGE < 65 then AGEGR1 = "<65";
        else if AGE < 75 then AGEGR1 = "65-74";
        else AGEGR1 = ">=75";
    end;

    SAFFL = "Y";
    keep USUBJID STUDYID SITEID SUBJID AGE AGEU AGEGR1 SEX RACE ETHNIC
         TRT01P TRT01PN TRT01A TRT01AN SAFFL;

    label
        USUBJID = "Unique Subject Identifier"
        STUDYID = "Study Identifier"
        SITEID  = "Study Site Identifier"
        SUBJID  = "Subject Identifier"
        AGE     = "Age"
        AGEU    = "Age Units"
        AGEGR1  = "Age Group 1"
        SEX     = "Sex"
        RACE    = "Race"
        ETHNIC  = "Ethnicity"
        TRT01P  = "Planned Treatment for Period 01"
        TRT01PN = "Planned Treatment for Period 01 (N)"
        TRT01A  = "Actual Treatment for Period 01"
        TRT01AN = "Actual Treatment for Period 01 (N)"
        SAFFL   = "Safety Population Flag";
run;

/* Stop if ADSL is not one record per subject or does not have N=254. */
proc sql noprint;
    select count(*), count(distinct USUBJID)
    into :n_adsl, :n_adsl_unique
    from work.adsl;
quit;

%macro check_adsl;
    %if &n_adsl ne 254 or &n_adsl ne &n_adsl_unique %then %do;
        %put ERROR: ADSL expected 254 unique subjects, got &n_adsl rows / &n_adsl_unique unique subjects.;
        %abort cancel;
    %end;
%mend check_adsl;
%check_adsl;

/* ---------- 3. Build ADLB: left join LB to ADSL ---------- */
proc sql;
    create table work.adlb_tmp as
        select
            lb.USUBJID,
            adsl.TRT01P,
            adsl.TRT01PN,
            adsl.TRT01A,
            adsl.TRT01AN,
            lb.LBTEST,
            lb.LBTESTCD,
            lb.LBORRES,
            lb.LBORRESU,
            lb.LBSTRESN,
            lb.LBSTRESU,
            lb.LBSTNRHI,
            lb.LBSTNRLO,
            lb.LBSEQ,
            lb.LBDTC,
            case
                when lb.LBSTRESN > lb.LBSTNRHI then "H"
                when lb.LBSTRESN < lb.LBSTNRLO then "L"
                when not missing(lb.LBSTRESN) then "N"
                else ""
            end as AVALCAT1 length=2
        from work.lb_raw lb
        left join work.adsl adsl
            on lb.USUBJID = adsl.USUBJID
        order by lb.USUBJID, lb.LBSEQ;
quit;

data work.adlb;
    set work.adlb_tmp;
    label
        USUBJID = "Unique Subject Identifier"
        TRT01P  = "Planned Treatment for Period 01"
        TRT01PN = "Planned Treatment for Period 01 (N)"
        TRT01A  = "Actual Treatment for Period 01"
        TRT01AN = "Actual Treatment for Period 01 (N)"
        LBTEST  = "Lab Test Name"
        LBTESTCD = "Lab Test Code"
        LBORRES = "Result or Finding in Original Units"
        LBORRESU = "Original Units"
        LBSTRESN = "Numeric Result/Finding in Standard Units"
        LBSTRESU = "Standard Units"
        LBSTNRHI = "Reference Range Upper Limit-Standard Units"
        LBSTNRLO = "Reference Range Lower Limit-Standard Units"
        LBSEQ    = "Sequence Number"
        LBDTC    = "Date/Time of Specimen Collection"
        AVALCAT1 = "Lab Result Category H/L/N";
run;

/* ---------- 4. Persist ADaM datasets ---------- */
data out.adsl;
    set work.adsl;
run;

data out.adlb;
    set work.adlb;
run;

proc contents data=out.adsl varnum;
    title "ADSL Metadata";
run;
title;

proc contents data=out.adlb varnum;
    title "ADLB Metadata";
run;
title;

title "ADLB Result Category Count";
proc freq data=out.adlb;
    tables AVALCAT1 / nocum nopercent;
run;
title;
