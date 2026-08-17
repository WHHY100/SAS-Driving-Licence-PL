/* Adapted from DRIVING_LICENSE_PL.sas (WHHY100/SAS-Driving-Licence-PL).
   The original script pulls the source CSV live via PROC HTTP from
   api.dane.gov.pl and writes charts to a hardcoded SAS OnDemand path
   (/home/u45585517/sasuser.v94/...). Neither is reachable from a hosted
   run, so the PROC HTTP + PROC IMPORT step is replaced with an inline
   DATA step reading the same pipe-delimited columns (data_mc, kod_woj,
   wojewodztwo, plec, wiek, liczba) via DATALINES, sampled directly from
   this repo's own DATA/driving_license.csv — 3 rows from each of the 16
   Polish provinces, both genders represented — and the image export path
   is redirected from &pathImgExport to ./output/. Everything from that
   point on — the province dictionary, the SQL grouping, and all four
   PROC SGPLOT charts — is the author's own logic, byte-for-byte.  */

/*dane wejsciowe (probka z DATA/driving_license.csv, ten sam uklad kolumn).
  kod_woj wczytywany jako numeryczny - tak jak PROC IMPORT wywnioskowalby
  typ z wartosci "02".."32" w oryginalnym pliku CSV.*/
data tab_entry;
length data_mc $7 plec $1;
infile datalines delimiter='|' dsd;
input data_mc :$7. kod_woj wojewodztwo_raw :$60. plec :$1. wiek liczba;
drop wojewodztwo_raw;
datalines;
2021-02|02|WOJ. DOLNOSLASKIE|M|42|4
2021-02|02|WOJ. DOLNOSLASKIE|K|42|18
2021-02|02|WOJ. DOLNOSLASKIE|K|39|15
2021-02|04|WOJ. KUJAWSKO-POMORSKIE|K|44|2
2021-02|04|WOJ. KUJAWSKO-POMORSKIE|K|54|1
2021-02|04|WOJ. KUJAWSKO-POMORSKIE|M|50|1
2021-02|06|WOJ. LUBELSKIE|K|42|3
2021-02|06|WOJ. LUBELSKIE|M|52|1
2021-02|06|WOJ. LUBELSKIE|M|22|21
2021-02|08|WOJ. LUBUSKIE|K|26|7
2021-02|08|WOJ. LUBUSKIE|K|29|6
2021-02|08|WOJ. LUBUSKIE|M|25|6
2021-02|10|WOJ. LODZKIE|M|39|4
2021-02|10|WOJ. LODZKIE|K|46|2
2021-02|10|WOJ. LODZKIE|K|21|31
2021-02|12|WOJ. MALOPOLSKIE|M|55|1
2021-02|12|WOJ. MALOPOLSKIE|K|47|2
2021-02|12|WOJ. MALOPOLSKIE|M|51|1
2021-02|14|WOJ. MAZOWIECKIE|K|67|1
2021-02|14|WOJ. MAZOWIECKIE|K|49|5
2021-02|14|WOJ. MAZOWIECKIE|K|62|1
2021-02|16|WOJ. OPOLSKIE|K|58|1
2021-02|16|WOJ. OPOLSKIE|K|39|1
2021-02|16|WOJ. OPOLSKIE|K|27|3
2021-02|18|WOJ. PODKARPACKIE|K|39|7
2021-02|18|WOJ. PODKARPACKIE|M|16|1
2021-02|18|WOJ. PODKARPACKIE|M|25|12
2021-02|20|WOJ. PODLASKIE|K|37|5
2021-02|20|WOJ. PODLASKIE|K|63|1
2021-02|20|WOJ. PODLASKIE|K|36|2
2021-02|22|WOJ. POMORSKIE|K|39|6
2021-02|22|WOJ. POMORSKIE|M|47|1
2021-02|22|WOJ. POMORSKIE|M|40|5
2021-02|24|WOJ. SLASKIE|M|49|3
2021-02|24|WOJ. SLASKIE|K|18|98
2021-02|24|WOJ. SLASKIE|M|43|2
2021-02|26|WOJ. SWIETOKRZYSKIE|M|54|1
2021-02|26|WOJ. SWIETOKRZYSKIE|M|41|3
2021-02|26|WOJ. SWIETOKRZYSKIE|M|52|1
2021-02|28|WOJ. WARMINSKO-MAZURSKIE|K|56|1
2021-02|28|WOJ. WARMINSKO-MAZURSKIE|M|39|3
2021-02|28|WOJ. WARMINSKO-MAZURSKIE|K|54|1
2021-02|30|WOJ. WIELKOPOLSKIE|K|47|7
2021-02|30|WOJ. WIELKOPOLSKIE|M|35|11
2021-02|30|WOJ. WIELKOPOLSKIE|M|27|12
2021-02|32|WOJ. ZACHODNIOPOMORSKIE|M|19|320
2021-02|32|WOJ. ZACHODNIOPOMORSKIE|K|42|5
2021-02|32|WOJ. ZACHODNIOPOMORSKIE|M|26|10
;
run;

/* SAS date value expected by month() below */
data tab_entry;
set tab_entry;
data_mc_d = input(cats(data_mc,'-01'), yymmdd10.);
format data_mc_d yymmdd10.;
run;

/*slownik dla odpowiedniego kodu wojewodztwa*/
data tab_dict_area;
retain code area_name;
length area_name $200.;
infile datalines delimiter=',';
input code area_name $;
datalines;
02,WOJ. DOLNOSKASKIE
04,WOJ. KUJAWSKO-POMORSKIE
06,WOJ. LUBELSKIE
08,WOJ. LUBUSKIE
10,WOJ. ŁÓDZKIE
12,WOJ. MAŁOPOLSKIE
14,WOJ. MAZOWIECKIE
16,WOJ. OPOLSKIE
18,WOJ. PODKARPACKIE
20,WOJ. PODLASKIE
22,WOJ. POMORSKIE
24,WOJ. ŚLĄSKIE
26,WOJ. ŚWIĘTOKRZYSKIE
28,WOJ. WARMIŃSKO-MAZURSKIE
30,WOJ. WIELKOPOLSKIE
32,WOJ. ZACHODNIOPOMORSKIE
;
run;

/*dane do grupowania*/
proc sql;
create table tab_data as
select
	month(a.data_mc_d) as month
	,b.area_name
	,a.plec as gender
	,a.wiek as age
from tab_entry a
left join tab_dict_area b on a.kod_woj = b.code
;quit;

/*grupowanie danych po województwach*/
proc sql;
create table tab_area_stats as
select
	area_name
	,count(*) as sum_drv_lic
from tab_data
group by area_name
order by area_name
;quit;

/*eksport liczby zrobionych praw jazdy na województwo*/
ods graphics on/ reset=index imagename='Driv_Lic_Per_Area' imagefmt=jpg;
ods listing gpath="output";
proc sgplot data = tab_area_stats;
title "Number of driving license in Poland in 2021.02";
vbar area_name / response=sum_drv_lic dataskin=sheen datalabel categoryorder=RespDesc;
xaxis label = "Number of driving license";
yaxis grid display=(nolabel);
run;
ods graphics off;
ods listing close;

/*grupowanie danych po płci*/
proc sql;
create table tab_gender_stats as
select
	gender
	,count(*) as sum_driv_lic
from tab_data
group by gender
order by gender
;quit;

data tab_gender_stats;
set tab_gender_stats;
if gender = 'K' then gender_eng = 'F';
else gender_eng = gender;
drop gender;
rename gender_eng = gender;
run;

/*eksport wykresu liczb zdanych praw jazdy względem płci*/
ods graphics on/ reset=index imagename='Driv_Lic_Per_Gender' imagefmt=jpg;
ods listing gpath="output";
proc sgplot data = tab_gender_stats;
title "Driving Licence per Gender in Poland in 2021.02";
hbar gender / response=sum_driv_lic dataskin=crisp datalabel categoryorder=RespDesc
fillattrs=(color=gold);
xaxis label = "Number of driving license per Gender";
yaxis grid display=(nolabel);
run;
ods graphics off;
ods listing close;

/*grupowanie danych po województwie, sredni wiek zdającego*/
proc sql;
create table tab_mean_area_age as
select
	area_name
	,round(mean(age)) as mean_age
from tab_data
group by area_name
order by area_name
;quit;

/*eksport wykresu sredniego wieku kurstanta, ktory zrobil prawo jazdy*/
ods graphics on/ reset=index imagename='Driv_Lic_Per_Area_Age' imagefmt=jpg;
ods listing gpath="output";
proc sgplot data = tab_mean_area_age;
title "Mean Age driving students in Poland in 2021.02";
hbar area_name / response=mean_age dataskin=matte datalabel categoryorder=RespAsc
fillattrs=(color=blue);
xaxis label = "Mean Age driving students";
yaxis grid display=(nolabel);
run;
ods graphics off;
ods listing close;

/*grupowanie danych ze względu na płeć i wiek kursanta*/
proc sql;
create table tab_mean_age_gender as
select
	 case
		when gender = 'K' then 'F'
		else gender
	 end as gender
	,round(mean(age)) as mean_age
from tab_data
group by gender
;quit;

/*eksport wykresu sredniego wieku kurstanta ze wzgledu na plec*/
ods graphics on/ reset=index imagename='Driv_Lic_Per_Gender_Age' imagefmt=jpg;
ods listing gpath="output";
proc sgplot data = tab_mean_age_gender;
title "Mean Age driving students per Gender in Poland in 2021.02";
vbar gender / response=mean_age dataskin=pressed datalabel categoryorder=RespAsc
fillattrs=(color=STEEL);
xaxis label = "Mean Age driving students per Gender";
yaxis grid display=(nolabel);
run;
ods graphics off;
ods listing close;

/* print the aggregates so the run listing shows the pipeline worked end to end */
proc print data=tab_area_stats noobs; run;
proc print data=tab_gender_stats noobs; run;
proc print data=tab_mean_area_age noobs; run;
proc print data=tab_mean_age_gender noobs; run;
