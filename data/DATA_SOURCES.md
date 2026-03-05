# Data Sources Documentation

Document all external data sources used in this repository.

## Template

### Source Name
- **URL/Endpoint**: [Link or API endpoint]
- **Type**: CSV, JSON, API, Database, etc.
- **Download Date**: YYYY-MM-DD
- **Last Updated**: YYYY-MM-DD
- **Refresh Frequency**: Daily, Weekly, Manual, etc.

**Schema/Columns**:
- Column 1: Description
- Column 2: Description

**Notes**:
- Any data quality issues
- Authentication requirements
- Limitations or disclaimers

---

## Your Data Sources

### World Bank Macro Indicators (Country Annual)
- **URL/Endpoint**: https://api.worldbank.org/v2/country/all/indicator/{indicator_code}
- **Type**: API → CSV
- **Download Date**: 2026-03-04
- **Last Updated**: 2026-03-04 (from API response)
- **Refresh Frequency**: Manual / On demand
- **Path**: data/raw/world_bank_macro_country_annual.csv

**Schema/Columns**:
- countryiso3code: ISO3 code
- country_name: Country/area name
- year: Year
- value: Indicator value
- indicator_code: World Bank code
- indicator_name: Friendly indicator name

**Notes**:
- Includes inflation, GDP growth, population growth, unemployment, and life expectancy.
- Coverage spans 1960+ depending on indicator/country.

---

### WHO FluNet (Virological Weekly)
- **URL/Endpoint**: https://xmart-api-public.who.int/FLUMART/VIW_FNT?$format=csv
- **Type**: CSV API export
- **Download Date**: 2026-03-04
- **Refresh Frequency**: Weekly (source), Manual refresh (local)
- **Path**: data/raw/who_flunet_virological_weekly.csv

**Schema/Columns**:
- COUNTRY_CODE, COUNTRY_AREA_TERRITORY, ISO_YEAR, ISO_WEEK
- Influenza subtype positives, negatives, RSV and related fields
- Includes ILI activity field (`ILI_ACTIVITY`)

**Notes**:
- Country-level weekly virological surveillance data.
- Public WHO GISRS data feed.

---

### WHO FluID (Epidemiological Weekly ILI/SARI/ARI/Pneumonia)
- **URL/Endpoint**: https://xmart-api-public.who.int/FLUMART/VIW_FID_EPI?$format=csv
- **Type**: CSV API export
- **Download Date**: 2026-03-04
- **Refresh Frequency**: Weekly (source), Manual refresh (local)
- **Path**: data/raw/who_fluid_epidemiological_weekly.csv

**Schema/Columns**:
- COUNTRY_CODE, COUNTRY_AREA_TERRITORY, ISO_YEAR, ISO_WEEK
- ILI_CASE, ILI_OUTPATIENTS, SARI_CASE, ARI_CASE, PNEU_CASE and related rates

**Notes**:
- This is the main WHO weekly epidemiological dataset for ILI-like metrics by country.

---

### WHO Influenza Metadata Dictionary
- **URL/Endpoint**: https://xmart-api-public.who.int/FLUMART/VIW_FLU_METADATA?$format=csv
- **Type**: CSV
- **Download Date**: 2026-03-04
- **Path**: data/raw/who_flu_metadata.csv

**Notes**:
- Field descriptions for WHO FluNet/FluID extracts.

---

### Google Trends - Cough
- **URL/Endpoint**: Google Trends via `pytrends` (unofficial)
- **Type**: API client output (CSV/JSON)
- **Download Date**: 2026-03-04
- **Paths**:
	- data/raw/google_trends_cough_global_weekly.csv
	- data/raw/google_trends_cough_country_annual_panel.csv
	- data/raw/google_trends_cough_notes.json

**Notes**:
- On this run, Google returned anti-bot/rate-limit responses (HTTP 429), so CSV files were created as placeholders and details are in `google_trends_cough_notes.json`.
- Re-run later or with rotating proxies if Google blocks continue.

---

### S&P 500 Company Price Panel (Monthly)
- **URL/Endpoint**: Yahoo Finance (via `yfinance`)
- **Type**: API client output (CSV)
- **Download Date**: 2026-03-04
- **Paths**:
	- data/raw/sp500_monthly_ohlcv_panel.csv
	- data/raw/sp500_company_metadata.csv

**Schema/Columns**:
- date, ticker, open, high, low, close, adj_close, volume

**Notes**:
- Downloaded for a broad seeded list of 100 major S&P 500 tickers.
- Monthly history reaches as far back as data availability per ticker.

---

### Download Manifest
- **Type**: Local/Generated
- **Path**: data/raw/public_timeseries_manifest.json

**Notes**:
- Lists generated files and execution timestamp for reproducibility.
