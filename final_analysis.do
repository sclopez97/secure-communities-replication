*******************************************************************************
* RMDA III Final Project
* Secure Communities and the employment of non-citizen men
* Santiago Campos Lopez
*
* final_analysis.do
* Folder setup:
*   data/     IPUMS extract (usa_00003.dta,
*   output/   figures and results tables this file makes
* Side questions (sectors, US-born men, TX/CA/IL synthetic controls) are
* in robustness.do, run after this one
*******************************************************************************

clear all
set more off
capture log close


global root "/Users/santiagocampos-lopez/Desktop/RMDA III/Final Project"
cd "$root"
capture mkdir "output"

log using "final_analysis.log", text replace

foreach p in drdid csdid synth {
	capture which `p'
	if _rc ssc install `p', all
}

global seed 12345



* 0. Setup

* Runs csdid, keeps the overall ATT (estat simple), saves the event study,
* and tests whether the years before treatment are jointly zero
* (year -1 is the base year). Everything goes into one results table.
capture program drop runcs
program define runcs
	syntax varlist(min=1) [iw/] , ctrl(string) name(string) label(string) ///
		[panel]
	gettoken y xs : varlist
	if "`panel'" != "" local iv "ivar(statefip)"
	local nobs = _N
	display _newline "***** `label' *****"
	csdid `y' `xs' [iw = `exp'], `iv' time(year) gvar(gvar) `ctrl' ///
		cluster(statefip) rseed($seed)
	estat simple
	matrix T = r(table)
	local b  = T[1,1]
	local se = T[2,1]
	estat event, post saving("output/event_`name'.dta", replace)
	test Tm6 Tm5 Tm4 Tm3 Tm2
	local p = r(p)
	quietly tab statefip if gvar == 0
	local nctrl = r(r)
	post res ("`name'") ("`label'") ("`ctrl'") (`nctrl') (`nobs') ///
		(`b') (`se') (`p')
end

postfile res str20 name str70 label str15 ctrl nctrl nobs ///
	att se pretrend_p using "output/results_did.dta", replace

* 1. Clean the ACS extract and merge on the rollout dates

* IPUMS ACS 1-year samples 2005-2014. I only load men 20-64. but stops in 2011 because by 2012 every state has the program

use year statefip gq perwt sex age hispan bpl yrimmig citizen educd empstat ///
	using "data/usa_00003.dta" ///
	if sex == 1 & inrange(age, 20, 64) & inrange(year, 2005, 2011), clear

* Households only. The 2005 ACS didn't survey group quarters (prisons,
* dorms, etc.), so keeping them would make 2005 look different on its own.
keep if inlist(gq, 1, 2, 5)

* employed out of everybody (not just the labor force)
gen employed = (empstat == 1) if inlist(empstat, 1, 2, 3)

* citizen: 0 = born in US, 1 = born abroad to US parents, 2 = naturalized,
*          3 = not a citizen
gen noncitizen = (citizen == 3)
gen usborn     = (citizen == 0)

* education from educd: 2-61 no diploma, 62-64 HS/GED
gen hsless = inrange(educd, 2, 64)
gen nohs   = inrange(educd, 2, 61)

* likely undocumented: no legal status question in the ACS, so I use the
* usual stand-ins. Not a citizen, born in Mexico (200) or Central America
* (210), came in 1982 or later (too late for the 1986 amnesty), HS or less.
gen proxy = noncitizen & inlist(bpl, 200, 210) & yrimmig >= 1982 & hsless

assert !missing(employed)

* merge on the rollout (Urban Institute, first year active in the state)
merge m:1 statefip year using "data/secure_communities_state_year_2000_2020.dta"
assert _merge != 1
keep if _merge == 3
drop _merge

* csdid wants the first treated year, 0 if not treated in the window.
* The 8 states that start in 2012 (AK DC ME MN NH NJ ND VT) are 0.
gen gvar = sc_first_year
replace gvar = 0 if sc_first_year > 2011

egen tag_s = tag(statefip)
count if tag_s & gvar == 0
assert r(N) == 8
drop tag_s

* quick look at the groups
tab year noncitizen
summarize employed [aw = perwt] if noncitizen
summarize employed [aw = perwt] if proxy

* New Jersey's share of the untreated non-citizens (it's most of them)
count if noncitizen & gvar == 0
local all = r(N)
count if noncitizen & gvar == 0 & statefip == 34
display "NJ share of untreated non-citizen men: " %4.2f r(N) / `all'

compress
save "data/analysis_data.dta", replace

* 2. Main event study: non-citizen men

* Clustered by state since that's where treatment is assigned.
use "data/analysis_data.dta", clear
keep if noncitizen


runcs employed [iw = perwt], ctrl(nevertreated) name(noncit_never) ///
	label("Non-citizen men, never-treated states")


runcs employed [iw = perwt], ctrl(notyet) name(noncit_notyet) ///
	label("Non-citizen men, not-yet-treated states")



* 3. Triple diff: non-citizen men vs citizen men in the same state


* csdid has no triple diff option, so I take the employment rate of each group in each state-year, subtract, and run the DiD on the gap. Anything that hits everybody in the state the same way (like the recession) drops out. Weighted by the state's average number of non-citizen men. Two comparison groups: all citizen men, and US-born men with HS or less (closer to the non-citizens in schooling).

use "data/analysis_data.dta", clear
gen one = 1
gen c_cit   = !noncitizen
gen c_usbhs = usborn & hsless

tempfile micro sy
save `micro'

keep if noncitizen
collapse (mean) emp_non = employed (rawsum) pop_non = perwt n_non = one ///
	[pw = perwt], by(statefip year gvar)
save `sy'

foreach c in cit usbhs {
	use `micro', clear
	keep if c_`c'
	collapse (mean) emp_`c' = employed [pw = perwt], by(statefip year)
	merge 1:1 statefip year using `sy', nogenerate
	save `sy', replace
}

count
assert r(N) == 357
gen gap_cit   = emp_non - emp_cit
gen gap_usbhs = emp_non - emp_usbhs
bysort statefip: egen wt = mean(pop_non)
xtset statefip year
save "output/state_year_gaps.dta", replace

runcs gap_cit [iw = wt], ctrl(nevertreated) panel name(gap_cit_never) ///
	label("Gap vs all citizen men, never-treated")
runcs gap_cit [iw = wt], ctrl(notyet) panel name(gap_cit_notyet) ///
	label("Gap vs all citizen men, not-yet-treated")
runcs gap_usbhs [iw = wt], ctrl(notyet) panel name(gap_usbhs_notyet) ///
	label("Gap vs US-born HS or less, not-yet-treated")

* 4. Dropping New Jersey

* NJ is about 3/4 of the non-citizen men in the untreated states, so the "comparison group" is mostly one state. Without it the pre-trends pass, but citizens fall too, so the gap goes back to about zero.

use "data/analysis_data.dta", clear
keep if noncitizen & statefip != 34
runcs employed [iw = perwt], ctrl(notyet) name(noncit_notyet_noNJ) ///
	label("Non-citizen men, not-yet-treated, no NJ")

use "output/state_year_gaps.dta", clear
drop if statefip == 34
xtset statefip year
runcs gap_usbhs [iw = wt], ctrl(nevertreated) panel name(gap_usbhs_never_noNJ) ///
	label("Gap vs US-born HS or less, never-treated, no NJ")
runcs gap_cit [iw = wt], ctrl(nevertreated) panel name(gap_cit_never_noNJ) ///
	label("Gap vs all citizen men, never-treated, no NJ")

* 5. Likely-undocumented men

use "data/analysis_data.dta", clear
keep if proxy
count

gen age_c  = age - 35
gen age_c2 = age_c^2
gen yrs_us = year - yrimmig
gen recent = (yrs_us <= 5)
gen mid    = inrange(yrs_us, 6, 15)
gen mexico = (bpl == 200)
local X age_c age_c2 nohs recent mid mexico

runcs employed [iw = perwt], ctrl(notyet) name(proxy_notyet) ///
	label("Likely undocumented, not-yet, no controls")
runcs employed `X' [iw = perwt], ctrl(notyet) name(proxy_cov) ///
	label("Likely undocumented, not-yet, with controls")

drop if statefip == 34
runcs employed [iw = perwt], ctrl(notyet) name(proxy_notyet_noNJ) ///
	label("Likely undocumented, not-yet, no controls, no NJ")
runcs employed `X' [iw = perwt], ctrl(notyet) name(proxy_cov_noNJ) ///
	label("Likely undocumented, not-yet, with controls, no NJ")


postclose res

* Event study figures

capture program drop evgraph
program define evgraph
	syntax , name(string) title(string) note(string) file(string) gname(string)
	use "output/event_`name'.dta", clear
	twoway (rcap conf_low conf_high event_time, lcolor(navy)) ///
		(scatter estimate event_time, mcolor(navy)), ///
		yline(0, lcolor(gs8)) xline(-0.5, lpattern(dash) lcolor(gs8)) ///
		xlabel(-6(1)3) ylabel(, format(%4.2f)) ///
		xtitle("Years since Secure Communities started in the state") ///
		ytitle("Effect on share employed") legend(off) ///
		title("`title'") note("`note'" ///
		"95% simultaneous bands, clustered by state. Year -1 is the base.") ///
		name(`gname', replace)
	graph export "output/`file'.png", replace width(2000)
end

evgraph, name(noncit_never) file(fig1_event_noncit) gname(fig1) ///
	title("Non-citizen men 20-64") ///
	note("Callaway-Sant'Anna, compared to the 8 states without the program through 2011.")

evgraph, name(proxy_cov) file(fig2_event_undoc) gname(fig2) ///
	title("Likely-undocumented men") ///
	note("Non-citizen, born Mexico/Central America, arrived 1982+, HS or less. Not-yet-treated comparison, with controls.")



* 6. Synthetic control for New Jersey

* NJ didn't turn the program on until 2012. Most states that looked like it had it by 2008-2010. So I build "synthetic NJ" out of 2008-2010 adopters, matched on 2005-2007 when nobody had it: 2008-2011: NJ minus synthetic NJ = effect of NOT having the program (sign flipped: if the program costs jobs, NJ pulls ahead) 2012-2014: NJ gets it too, so the gap should close My extract goes to 2014, so I reload the data for this part.

use year statefip gq perwt sex age hispan citizen educd empstat ///
	using "data/usa_00003.dta" if sex == 1 & inrange(age, 20, 64), clear
keep if inrange(year, 2005, 2014) & inlist(gq, 1, 2, 5)

gen employed   = (empstat == 1) if inlist(empstat, 1, 2, 3)
gen noncitizen = (citizen == 3)
gen hisp       = inrange(hispan, 1, 4)
gen hsless     = inrange(educd, 2, 64)
gen one        = 1

collapse (mean) emp = employed hisp hsless age (rawsum) n = one ///
	[pw = perwt], by(statefip year noncitizen)
reshape wide emp hisp hsless age n, i(statefip year) j(noncitizen)
rename (emp0 emp1 hisp1 hsless1 age1 n1) ///
	(emp_cit emp_non hisp_non hs_non age_non n_non)
merge 1:1 statefip year using "data/secure_communities_state_year_2000_2020.dta", ///
	keep(match) nogenerate
count
assert r(N) == 510

* Donors: states that started in 2008-2010, with enough non-citizen men in the ACS that their rates aren't just noise. (When I let 2011 states in, synth put most of the weight on Colorado, which was untreated until 2011, so that version didn't make sense.)

bysort statefip: egen avg_n_non = mean(n_non)
gen donor = inrange(sc_first_year, 2008, 2010) & avg_n_non >= 300
keep if donor | statefip == 34
xtset statefip year
save "output/synth_nj_state_year.dta", replace
levelsof statefip if donor, local(donors)

local preds emp_non(2005) emp_non(2006) emp_non(2007) hisp_non hs_non age_non emp_cit
synth emp_non `preds', trunit(34) trperiod(2008) counit(`donors') ///
	xperiod(2005(1)2007) mspeperiod(2005(1)2007) ///
	resultsperiod(2005(1)2014) keep("output/synth_nj.dta") replace
matrix list e(W_weights)

* placebo: pretend each donor is NJ, compare post/pre RMSPE ratios

* (also keeping each state's gap by year for the placebo figure)
clear
gen _time = .
save "output/synth_nj_placebo_gaps.dta", replace emptyok
use "output/synth_nj_state_year.dta", clear

tempname pl
postfile `pl' statefip pre post avgpost using "output/synth_nj_placebos.dta", replace
foreach u in 34 `donors' {
	local others : list donors - u
	quietly synth emp_non `preds', trunit(`u') trperiod(2008) counit(`others') ///
		xperiod(2005(1)2007) mspeperiod(2005(1)2007) ///
		resultsperiod(2005(1)2011) keep("`c(tmpdir)'/pl.dta") replace
	preserve
	use "`c(tmpdir)'/pl.dta", clear
	keep if !missing(_time)
	gen d = _Y_treated - _Y_synthetic
	gen d2 = d^2
	quietly summarize d2 if _time <= 2007
	local pre = sqrt(r(mean))
	quietly summarize d2 if inrange(_time, 2008, 2011)
	local post = sqrt(r(mean))
	quietly summarize d if inrange(_time, 2008, 2011)
	post `pl' (`u') (`pre') (`post') (r(mean))
	keep _time d
	gen statefip = `u'
	append using "output/synth_nj_placebo_gaps.dta"
	save "output/synth_nj_placebo_gaps.dta", replace
	restore
}
postclose `pl'

use "output/synth_nj_placebos.dta", clear
gen ratio = post / pre
gsort -ratio
gen rank = _n
list if statefip == 34, noobs clean
quietly summarize rank if statefip == 34
display "NJ placebo p-value = " %4.2f r(mean) / _N

* figure
use "output/synth_nj.dta", clear
keep if !missing(_time)
gen diff = _Y_treated - _Y_synthetic
list _time _Y_treated _Y_synthetic diff, noobs clean
quietly summarize _Y_treated
local top = r(max) + 0.012
twoway (line _Y_treated _time, lcolor(navy) lwidth(medthick)) ///
	(line _Y_synthetic _time, lcolor(orange) lpattern(dash) lwidth(medthick)), ///
	xline(2008 2012, lpattern(dash) lcolor(gs5) lwidth(medium)) ///
	text(`top' 2008 "Donor states start SC", place(e) size(small)) ///
	text(`top' 2012 "NJ starts SC", place(e) size(small)) ///
	xlabel(2005(1)2014) ylabel(0.80(0.02)0.90, format(%4.2f)) yscale(range(. `top')) ///
	legend(order(1 "New Jersey" 2 "Synthetic NJ") position(6) rows(1)) ///
	xtitle("") ytitle("Share of non-citizen men employed") ///
	title("New Jersey vs synthetic New Jersey") ///
	note("Synthetic NJ = Florida 51%, South Carolina 43%, Maryland 7% (all started SC 2009-2010)." ///
	"Matched on 2005-2007, before any state had the program.") ///
	name(fig3, replace)
graph export "output/fig3_synth_nj.png", replace width(2000)

* same thing as a gap (NJ minus synthetic), with every donor's placebo gap in gray. If NJ's line doesn't stand out from the gray ones, the gap isn't anything special.
use "output/synth_nj_placebo_gaps.dta", clear
drop if statefip == 34
append using "output/synth_nj.dta", keep(_time _Y_treated _Y_synthetic)
replace statefip = 34 if missing(statefip)
replace d = _Y_treated - _Y_synthetic if statefip == 34
keep if !missing(_time, d)
local plac
levelsof statefip if statefip != 34, local(pls)
foreach u of local pls {
	local plac `plac' (line d _time if statefip == `u', lcolor(gs12) lwidth(thin))
}
twoway `plac' (line d _time if statefip == 34, lcolor(navy) lwidth(thick)), ///
	yline(0, lcolor(gs8)) ///
	xline(2008 2012, lpattern(dash) lcolor(gs5) lwidth(medium)) ///
	xlabel(2005(1)2014) ylabel(, format(%4.2f)) legend(off) ///
	xtitle("") ytitle("Gap in share employed (state minus synthetic)") ///
	title("New Jersey's gap vs placebo gaps") ///
	note("Navy = New Jersey. Gray = each donor state run as if it were the treated one (through 2011)." ///
	"Dashed lines: donor states start SC (2008), NJ starts SC (2012).") ///
	name(fig3b, replace)
graph export "output/fig3b_synth_nj_gap.png", replace width(2000)

* 7. Results table

use "output/results_did.dta", clear
gen ci_low  = att - 1.96 * se
gen ci_high = att + 1.96 * se
format att se ci_low ci_high %7.4f
format pretrend_p %5.3f
list label nctrl att se pretrend_p, noobs sep(0) abbreviate(20)
export delimited using "output/results_did.csv", replace

log close
