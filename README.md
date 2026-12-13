# Secure Communities and the employment of non-citizen men

Final project for 7220: Advanced Topics in Impact Evaluation, Santiago Campos Lopez.

The question is whether the state-by-state rollout of Secure Communities (2008-2012), the program that checked fingerprints from local jails against immigration records, changed employment among non-citizen men aged 20-64. The project follows East et al. (2023, *Journal of Labor Economics* 41(4)) but works at the state level with the ACS. It uses staggered difference-in-differences (Callaway and Sant'Anna), triple differences, and synthetic controls.

## How to run it

1. Get the two data inputs below and put them in `data/`.
2. Open `final_analysis.do`, change `global root` to your folder, and run it in Stata. This is the main analysis. It takes about a minute and installs `csdid`, `drdid` and `synth` from SSC if they are missing.
3. Then run `robustness.do` (same `global root` line) for the side questions.
4. Figures and results tables are written to `output/`, and the logs are `final_analysis.log` and `robustness.log`.

## Data

### 1. ACS microdata (IPUMS USA): not included

IPUMS terms don't allow the microdata to be redistributed, so `data/usa_00003.dta` is not in this repository. To rebuild it, go to [usa.ipums.org](https://usa.ipums.org) and make an extract with these settings.

- **Samples:** ACS 1-year, 2005 through 2014 (10 samples).
- **Variables:** YEAR, SAMPLE, SERIAL, CBSERIAL, HHWT, CLUSTER, STATEFIP, STRATA, GQ, FOODSTMP, PERNUM, PERWT, SEX, AGE, HISPAN (HISPAND), BPL (BPLD), CITIZEN, YRNATUR, YRIMMIG, SPEAKENG, EDUC (EDUCD), EMPSTAT (EMPSTATD).
- **Cases:** no case selection. The do-file keeps men 20-64 itself.
- **Format:** Stata (.dta). Save it as `data/usa_00003.dta`.
- **Sector section (5b):** a second extract with the same settings plus CLASSWKR (CLASSWKRD), IND and INDNAICS, saved as `data/usa_00004.dta`. Since it contains everything in usa_00003, you could use it for the whole file.

The do-file only uses YEAR, STATEFIP, GQ, PERWT, SEX, AGE, HISPAN, BPL, YRIMMIG, CITIZEN, EDUCD and EMPSTAT, so an extract with just those variables works too.

`data/ipums_codebook_usa_00004.txt` lists the samples, variables and column layout of the extract, with the codes the do-files rely on. Full value labels are on each variable's IPUMS page.

**Citation:** Steven Ruggles, Sarah Flood, Matthew Sobek, et al. *IPUMS USA: Version 16.0* [dataset]. Minneapolis, MN: IPUMS, 2025. https://doi.org/10.18128/D010.V16.0. Accessed December 2026.

### 2. Secure Communities activation dates (Urban Institute): included

`data/secure_communities_state_year_2000_2020.dta` (and `.csv`) has one row per state and year with the first year the program was active in each state. It was built from the Urban Institute's State Immigration Policy Resource (Feb 2022 update). The original spreadsheet and coding notes are in `data/` (see `data/README_secure_communities.md`).

Rollout by first year active: 2008: 5 states | 2009: 10 | 2010: 20 | 2011: 8 | 2012: 8 (AK, DC, ME, MN, NH, NJ, ND, VT). The window stops in 2011, the last year with untreated states.

## What the do-files do

`final_analysis.do` (main story):

| Section | What it runs |
|---|---|
| 1 | Cleans the ACS (men 20-64 living in households, 2005-2011) and merges on the rollout dates |
| 2 | Event study for non-citizen men, with never-treated and not-yet-treated comparison states (Fig 1) |
| 3 | Triple diff: the gap between non-citizen men and citizen men in the same state (all citizens, and US-born men with HS or less) |
| 4 | The same estimates without New Jersey, which holds about 77% of non-citizen men in the untreated states |
| 5 | Likely-undocumented men (non-citizen, born in Mexico or Central America, arrived 1982 or later, HS or less), with and without controls (Fig 2) |
| 6 | Synthetic control for New Jersey (2005-2014), with placebo tests (Fig 3, and Fig 3b: gap vs placebo gaps) |
| 7 | Results table (`output/results_did.csv`) |

`robustness.do` (side questions):

| Section | What it runs |
|---|---|
| A | Sectors (descriptive): the share of all likely-undocumented men employed in construction, agriculture, manufacturing and food service, plus the share self-employed |
| B | US-born men by education, overall and by sector (substitutes vs complements) |
| C | Synthetic controls for Texas, California and Illinois, built from 2011-2012 adopters, with placebo tests in space and time (Fig 4) |
| | Results table (`output/results_robustness.csv`) |

## Public report

`docs/index.html` is the write-up (served with GitHub Pages), and `docs/report.pdf` is the same thing as a PDF. The figures in it are the original Stata exports. After rerunning the do-files, `bash build_site.sh` copies `output/fig*.png` into `docs/figures/` and rebuilds the PDF with Chrome.

## Folders

- `data/` holds the inputs. The IPUMS extract and `analysis_data.dta` are git-ignored.
- `output/` holds the figures (`fig1` to `fig4`) and the results tables.
- `docs/` holds the public report (HTML + PDF) and copies of the figures.
