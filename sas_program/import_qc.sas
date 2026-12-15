/*=============================================================
Program : import_qc.sas
Purpose : Read SDTM XPT files into WORK and run single/cross-domain QC
Input   : raw_data/dm.xpt vs.xpt ae.xpt lb.xpt
Output  : output/QC_Query_Report.rtf
Note    : Work datasets are used only inside this program/session.
          ADaM is created independently by adam.sas from the XPT files.
=============================================================*/
options nodate nonumber nocenter ls=120 ps=60;

/* project_root is defined by run_all.sas */

%let raw_dir      = &project_root.\raw_data;
%let output_dir   = &project_root.\output;

libname raw "&raw_dir";
libname out "&output_dir";

/* ---------- 1. Read XPT files into WORK ---------- */
libname dm_xpt xport "&raw_dir.\dm.xpt";
data work.dm;
    set dm_xpt.dm;
    USUBJID = strip(USUBJID);
run;
libname dm_xpt clear;

libname vs_xpt xport "&raw_dir.\vs.xpt";
data work.vs;
    set vs_xpt.vs;
    USUBJID = strip(USUBJID);
run;
libname vs_xpt clear;

libname ae_xpt xport "&raw_dir.\ae.xpt";
data work.ae;
    set ae_xpt.ae;
    USUBJID = strip(USUBJID);
run;
libname ae_xpt clear;

libname lb_xpt xport "&raw_dir.\lb.xpt";
data work.lb;
    set lb_xpt.lb;
    USUBJID = strip(USUBJID);
run;
libname lb_xpt clear;

/* ---------- 2. Single-domain checks ---------- */

/* 2.1 DM: duplicate USUBJID */
proc sort data=work.dm out=work.dm_sorted;
    by USUBJID;
run;

data work.qc_dup_usubjid;
    set work.dm_sorted;
    by USUBJID;
    if first.USUBJID and last.USUBJID then delete;
run;

/* 2.2 VS: impossible height/weight or systolic blood pressure */
data work.qc_vs_invalid;
    set work.vs;
    where (VSTESTCD in ("HEIGHT", "WEIGHT") and VSSTRESN <= 0)
       or (VSTESTCD = "SYSBP" and (VSSTRESN > 300 or VSSTRESN < 20));
run;

/* 2.3 AE: preferred term missing */
data work.qc_ae_missing;
    set work.ae;
    where missing(AEDECOD);
run;

/* 2.4 LB: test exists but numeric result is missing */
data work.qc_lb_missing;
    set work.lb;
    where missing(LBSTRESN) and not missing(LBTEST);
run;

/* ---------- 3. Cross-domain checks: orphan subjects ---------- */
proc sort data=work.dm(keep=USUBJID) out=work.dm_usubjid nodupkey;
    by USUBJID;
run;

proc sort data=work.vs(keep=USUBJID) out=work.vs_usubjid nodupkey;
    by USUBJID;
run;

data work.qc_vs_not_in_dm;
    merge work.vs_usubjid(in=ina)
          work.dm_usubjid(in=indm);
    by USUBJID;
    if ina and not indm;
    DOMAIN = "VS";
    keep USUBJID DOMAIN;
run;

proc sort data=work.ae(keep=USUBJID) out=work.ae_usubjid nodupkey;
    by USUBJID;
run;

data work.qc_ae_not_in_dm;
    merge work.ae_usubjid(in=ina)
          work.dm_usubjid(in=indm);
    by USUBJID;
    if ina and not indm;
    DOMAIN = "AE";
    keep USUBJID DOMAIN;
run;

proc sort data=work.lb(keep=USUBJID) out=work.lb_usubjid nodupkey;
    by USUBJID;
run;

data work.qc_lb_not_in_dm;
    merge work.lb_usubjid(in=ina)
          work.dm_usubjid(in=indm);
    by USUBJID;
    if ina and not indm;
    DOMAIN = "LB";
    keep USUBJID DOMAIN;
run;

/* ---------- 4. Combine all QC findings ---------- */
data work.all_qc;
    length DOMAIN $8 USUBJID $40 QCTEXT $200;
    set work.qc_dup_usubjid(in=in_dup)
        work.qc_vs_invalid(in=in_vs)
        work.qc_ae_missing(in=in_ae)
        work.qc_lb_missing(in=in_lb)
        work.qc_vs_not_in_dm(in=in_vs_orphan)
        work.qc_ae_not_in_dm(in=in_ae_orphan)
        work.qc_lb_not_in_dm(in=in_lb_orphan);

    if in_dup then do;
        DOMAIN = "DM";
        QCTEXT = "Duplicate USUBJID in DM";
    end;
    if in_vs then do;
        DOMAIN = "VS";
        QCTEXT = "Implausible VS result";
    end;
    if in_ae then do;
        DOMAIN = "AE";
        QCTEXT = "Missing AEDECOD";
    end;
    if in_lb then do;
        DOMAIN = "LB";
        QCTEXT = "LBTEST exists but LBSTRESN is missing";
    end;
    if in_vs_orphan then do;
        DOMAIN = "VS";
        QCTEXT = "USUBJID in VS but not in DM";
    end;
    if in_ae_orphan then do;
        DOMAIN = "AE";
        QCTEXT = "USUBJID in AE but not in DM";
    end;
    if in_lb_orphan then do;
        DOMAIN = "LB";
        QCTEXT = "USUBJID in LB but not in DM";
    end;
run;

/* ---------- 5. Write QC report ---------- */
ods rtf file="&output_dir.\QC_Query_Report.rtf" style=Journal;
title "SDTM QC Query Report - CDISC Pilot 01";
proc print data=work.all_qc noobs label;
    var DOMAIN USUBJID QCTEXT;
run;
title;
ods rtf close;
