# Secure Communities state-year data

Source: Urban Institute, State Immigration Policy Resource (Bernstein et al. 2022; Gelatt et al. 2017), last updated Feb 2022.
Downloaded 2026-12-02 from https://urban-data-catalog.s3.amazonaws.com/drupal-root-live/2022/02/16/Updated_Enforcement_Policies_Data.xlsx
(original kept here as Urban_Updated_Enforcement_Policies_Data_Feb2022.xlsx; sheet "Secure Communities (0,1)").

## Files
- secure_communities_state_year_2000_2020.csv / .dta: 51 states (incl. DC) x 2000-2020, long.
  - state, statefip (merges to IPUMS STATEFIP), year, sc_active (0/1), sc_first_year (first year sc_active=1).
- secure_communities_removals_by_fy.csv: SC removals by state and federal fiscal year (FY2009-FY2015 partial). Possible intensity measure.

## Coding notes
- Indicator is strictly 0/1. No fractional or partial-year values.
- Urban codes a state as active from ICE's reported state "activation date". Their note says some jurisdictions may have activated earlier or later than that date, so 1 means "SC active in the state", not "every county covered".
- Year is calendar year; the month of activation is not in the file.
- 2015-2016 are 0 (program suspended Nov 20, 2014 to Jan 25, 2017). 2014 is coded 1. Irrelevant if the panel ends in 2011.

## Rollout (first year active)
2008: 5 | 2009: 10 | 2010: 20 | 2011: 8 | 2012: 8 (all 51 treated by 2012)
Last year with untreated states: 2011 (43 treated, 8 untreated: AK, DC, ME, MN, NH, NJ, ND, VT).
