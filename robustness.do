*******************************************************************************
* RMDA III Final Project
* Secure Communities and the employment of non-citizen men
* Santiago Campos Lopez
*   A. Which sectors? (likely-undocumented men)
*   B. Did US-born men gain or lose? (substitutes vs complements)
*   C. Synthetic controls for big early-adopter states (TX, CA, IL)
********************************************************************************

clear all
set more off
capture log close

* change this if the folder moves
global root "/Users/santiagocampos-lopez/Desktop/RMDA III/Final Project"
cd "$root"
capture mkdir "output"

log using "robustness.log", text replace

foreach p in drdid csdid synth {
	capture which `p'
	if _rc ssc install `p', all
}

global seed 12345

* 0. Setup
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
	att se pretrend_p using "output/results_robustness.dta", replace

* A. Which sectors? (descriptive)

* Splitting employment into sectors. I can't just look at workers in each sector, because whether you work at all is the outcome. So each sector is
* its own outcome: "employed in construction" out of ALL the men in the sample, working or not. Same for agriculture, manufacturing, food service
* and self-employment

use year statefip gq perwt sex age bpl yrimmig citizen educd empstat ///
	classwkr indnaics using "data/usa_00004.dta" ///
	if sex == 1 & inrange(age, 20, 64) & inrange(year, 2005, 2011), clear
keep if inlist(gq, 1, 2, 5)

gen employed = (empstat == 1) if inlist(empstat, 1, 2, 3)
gen nohs     = inrange(educd, 2, 61)
gen proxy    = citizen == 3 & inlist(bpl, 200, 210) & yrimmig >= 1982 ///
	& inrange(educd, 2, 64)
gen noncitizen = (citizen == 3)
keep if noncitizen

* NAICS sector = first 2 digits of indnaics (31-33 is manufacturing). indnaics is filled in for people who worked in the last 5 years even if they aren't working now, so it only counts if they're employed.
gen naics2 = substr(indnaics, 1, 2)
gen s_constr = employed & naics2 == "23"
gen s_agri   = employed & naics2 == "11"
gen s_manuf  = employed & inlist(naics2, "31", "32", "33")
gen s_food   = employed & naics2 == "72"
gen s_self   = employed & classwkr == 1

merge m:1 statefip year using "data/secure_communities_state_year_2000_2020.dta", ///
	keep(match) nogenerate
gen gvar = sc_first_year
replace gvar = 0 if sc_first_year > 2011

* sector shares for the two groups
summarize employed s_* [aw = perwt] if proxy
summarize employed s_* [aw = perwt]

* likely-undocumented men, with the same controls as section 5 of final_analysis.do
keep if proxy
gen age_c  = age - 35
gen age_c2 = age_c^2
gen yrs_us = year - yrimmig
gen recent = (yrs_us <= 5)
gen mid    = inrange(yrs_us, 6, 15)
gen mexico = (bpl == 200)
local X age_c age_c2 nohs recent mid mexico

local Lconstr "construction"
local Lagri   "agriculture"
local Lmanuf  "manufacturing"
local Lfood   "accommodation & food service"
local Lself   "self-employed"

foreach s in constr agri manuf food self {
	runcs s_`s' `X' [iw = perwt], ctrl(notyet) name(sec_`s') ///
		label("Sector: `L`s'', likely undoc., with controls")
}
drop if statefip == 34
foreach s in constr agri manuf food self {
	runcs s_`s' `X' [iw = perwt], ctrl(notyet) name(sec_`s'_noNJ) ///
		label("Sector: `L`s'', likely undoc., with controls, no NJ")
}

* B. Did US-born men gain or lose? (substitutes vs complements)

* If deportation fear pulls undocumented men out of work, US-born men could gain (if they do the same jobs = substitutes) or lose (if their jobs depend on immigrant labor, like supervisors in construction = complements). East et al. find US-born men lost jobs, which points to complements. I split US-born men by education: HS or less (closer to substitutes) and some college or more (more likely complements).

use year statefip gq perwt sex age citizen educd empstat indnaics ///
	using "data/usa_00004.dta" ///
	if sex == 1 & inrange(age, 20, 64) & inrange(year, 2005, 2011) ///
	& citizen == 0, clear
keep if inlist(gq, 1, 2, 5)

gen employed = (empstat == 1) if inlist(empstat, 1, 2, 3)
gen naics2   = substr(indnaics, 1, 2)
gen s_constr = employed & naics2 == "23"
gen s_agri   = employed & naics2 == "11"
gen s_food   = employed & naics2 == "72"
gen edgrp    = cond(inrange(educd, 2, 64), 1, 2)
label define edgrp_lbl 1 "HS or less" 2 "Some college+"
label values edgrp edgrp_lbl

summarize employed s_* [aw = perwt] if edgrp == 1
summarize employed s_* [aw = perwt] if edgrp == 2

collapse (mean) employed s_constr s_agri s_food (rawsum) pop = perwt ///
	[pw = perwt], by(statefip year edgrp)
merge m:1 statefip year using "data/secure_communities_state_year_2000_2020.dta", ///
	keep(match) nogenerate keepusing(sc_first_year)
gen gvar = sc_first_year
replace gvar = 0 if sc_first_year > 2011
tempfile usb
save `usb'

local Lemployed "employed"
local Ls_constr "construction"
local Ls_agri   "agriculture"
local Ls_food   "food service"

forvalues e = 1/2 {
	local ed = cond(`e' == 1, "HS-", "college+")
	use `usb', clear
	keep if edgrp == `e'
	count
	assert r(N) == 357
	bysort statefip: egen wt = mean(pop)
	xtset statefip year
	foreach y in employed s_constr s_agri s_food {
		runcs `y' [iw = wt], ctrl(notyet) panel name(usb`e'_`y') ///
			label("US-born `ed': `L`y''")
	}
	drop if statefip == 34
	foreach y in employed s_constr s_agri s_food {
		runcs `y' [iw = wt], ctrl(notyet) panel name(usb`e'_`y'_noNJ) ///
			label("US-born `ed': `L`y'', no NJ")
	}
}


* C. Synthetic controls for big early-adopter states


* Flipped version: take a big state that started early. The 2011 states switch on in 2011, so the "after" years stop at 2010.
*   Texas (2008): fit 2005-2007, after 2008-2010
*   California, Illinois (2009): fit 2005-2008, after 2009-2010
* Outcome: employment of the likely-undocumented men (same group as section 5 of final_analysis.do).
* (I also tried NC and FL but couldn't get a decent pre-period fit, and I left out Arizona because of its own laws in 2008 and 2010.)

use year statefip gq perwt sex age bpl yrimmig citizen educd empstat ///
	using "data/usa_00003.dta" ///
	if sex == 1 & inrange(age, 20, 64) & inrange(year, 2005, 2010), clear
keep if inlist(gq, 1, 2, 5)
gen employed = (empstat == 1) if inlist(empstat, 1, 2, 3)
gen prx = citizen == 3 & inlist(bpl, 200, 210) & yrimmig >= 1982 & inrange(educd, 2, 64)
gen cit = inlist(citizen, 0, 1, 2)
gen one = 1

tempfile sy2
preserve
keep if cit
collapse (mean) emp_cit = employed [pw = perwt], by(statefip year)
save `sy2'
restore
keep if prx
collapse (mean) emp_prx = employed (rawsum) n_prx = one [pw = perwt], ///
	by(statefip year)
merge 1:1 statefip year using `sy2', nogenerate
merge 1:1 statefip year using "data/secure_communities_state_year_2000_2020.dta", ///
	keep(match) nogenerate
bysort statefip: egen avg_n_prx = mean(n_prx)
xtset statefip year

* donors: no program through 2010 and at least 50 of these men a year
bysort statefip: egen anymiss = max(missing(emp_prx))
levelsof statefip if sc_first_year >= 2011 & avg_n_prx >= 50 & anymiss == 0, ///
	local(donors)
levelsof state if sc_first_year >= 2011 & avg_n_prx >= 50 & anymiss == 0, clean

capture program drop dosynth
program define dosynth, rclass
	syntax , unit(integer) tr(integer) donors(numlist) [last(integer 2010) keep(string)]
	local pre = `tr' - 1
	local preds
	forvalues t = 2005/`pre' {
		local preds `preds' emp_prx(`t')
	}
	if "`keep'" == "" local keep "`c(tmpdir)'/synth_tmp.dta"
	quietly synth emp_prx `preds' emp_cit, trunit(`unit') trperiod(`tr') ///
		counit(`donors') xperiod(2005(1)`pre') mspeperiod(2005(1)`pre') ///
		resultsperiod(2005(1)`last') keep("`keep'") replace
	matrix W = e(W_weights)
	preserve
	use "`keep'", clear
	keep if !missing(_time)
	gen d  = _Y_treated - _Y_synthetic
	gen d2 = d^2
	quietly summarize d2 if _time < `tr'
	return scalar pre = sqrt(r(mean))
	quietly summarize d2 if inrange(_time, `tr', `last')
	return scalar post = sqrt(r(mean))
	quietly summarize d if inrange(_time, `tr', `last')
	return scalar avgpost = r(mean)
	restore
end

tempname sr
postfile `sr' str15 kind statefip trperiod pre post avgpost ///
	using "output/synth_early.dta", replace

* the real ones, plus a fake start one year early (should show nothing)
foreach u in 48 6 17 {
	local tr = cond(`u' == 48, 2008, 2009)
	dosynth, unit(`u') tr(`tr') donors(`donors') keep("output/synth_early_`u'.dta")
	post `sr' ("real") (`u') (`tr') (r(pre)) (r(post)) (r(avgpost))
	display _newline "state `u': pre RMSPE " %6.4f r(pre) ", avg gap after " %7.4f r(avgpost)
	matrix list W
	local fake = `tr' - 1
	dosynth, unit(`u') tr(`fake') donors(`donors') last(`fake')
	post `sr' ("time placebo") (`u') (`fake') (r(pre)) (r(post)) (r(avgpost))
}

* each donor pretending to be treated in 2008 and in 2009
foreach d of local donors {
	local others : list donors - d
	foreach tr in 2008 2009 {
		dosynth, unit(`d') tr(`tr') donors(`others')
		post `sr' ("space placebo") (`d') (`tr') (r(pre)) (r(post)) (r(avgpost))
	}
}
postclose `sr'

use "output/synth_early.dta", clear
gen ratio = post / pre
gen pval = .
foreach u in 48 6 17 {
	quietly summarize ratio if kind == "real" & statefip == `u'
	local r = r(mean)
	quietly summarize trperiod if kind == "real" & statefip == `u'
	local t = r(mean)
	quietly count if kind == "space placebo" & trperiod == `t' & ratio >= `r'
	local k = r(N)
	quietly count if kind == "space placebo" & trperiod == `t'
	replace pval = (`k' + 1) / (r(N) + 1) if kind == "real" & statefip == `u'
}
format pre post avgpost ratio pval %7.4f
list kind statefip trperiod pre avgpost ratio pval if kind != "space placebo", noobs clean
export delimited using "output/results_synth_early.csv", replace

* figure: three panels
local glist
foreach u in 48 6 17 {
	use "output/synth_early_`u'.dta", clear
	keep if !missing(_time)
	if `u' == 48 local nm "Texas (started 2008)"
	if `u' == 6  local nm "California (2009)"
	if `u' == 17 local nm "Illinois (2009)"
	local xl = cond(`u' == 48, 2008, 2009)
	twoway (line _Y_treated _time, lcolor(navy) lwidth(medthick)) ///
		(line _Y_synthetic _time, lcolor(orange) lpattern(dash) lwidth(medthick)), ///
		xline(`xl', lpattern(dash) lcolor(gs5) lwidth(medium)) ///
		text(0.94 `xl' " SC starts", place(e) size(small)) ///
		xlabel(2005 "05" 2006 "06" 2007 "07" 2008 "08" 2009 "09" 2010 "10") ///
		ylabel(, format(%4.2f)) legend(off) xtitle("") ytitle("Share employed") ///
		title("`nm'", size(medium)) name(g`u', replace) nodraw
	local glist `glist' g`u'
}
graph combine `glist', rows(1) ycommon xsize(9) ysize(3.5) name(fig4, replace) ///
	title("Likely-undocumented men vs synthetic twin") ///
	note("Solid = state, dashed orange = synthetic twin, dashed gray line = year SC starts in the state." ///
	"Twins built from states without the program through 2010 (2011 and 2012 adopters).")
graph export "output/fig4_synth_tx_ca_il.png", replace width(2400)

* Results table (A and B)


postclose res
use "output/results_robustness.dta", clear
format att se %7.4f
format pretrend_p %5.3f
list label att se pretrend_p, noobs sep(0) abbreviate(20)
export delimited using "output/results_robustness.csv", replace

log close
