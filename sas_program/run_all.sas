/*=============================================================
Program : run_all.sas
Purpose : Single entry point for the CDISC Pilot 01 SAS workflow
Order   : import_qc.sas -> adam.sas -> tlf_table.sas
Requirement: Update project_root below if the repository is cloned elsewhere.
=============================================================*/
options nodate nonumber nocenter ls=120 ps=60;

%let project_root = E:\CDISC_Pilot_Project_SAS;

%include "&project_root.\sas_program\import_qc.sas";
%include "&project_root.\sas_program\adam.sas";
%include "&project_root.\sas_program\tlf_table.sas";
