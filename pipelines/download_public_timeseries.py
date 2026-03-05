from __future__ import annotations

import json
import time
from io import StringIO
from datetime import datetime
from pathlib import Path
from typing import Any

import pandas as pd
import requests
import yfinance as yf
from pytrends.request import TrendReq


ROOT_DIR = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT_DIR / "data" / "raw"
RAW_DIR.mkdir(parents=True, exist_ok=True)


def _safe_get_json(url: str, params: dict[str, Any] | None = None, timeout: int = 60) -> Any:
    last_error: Exception | None = None
    for attempt in range(1, 6):
        try:
            response = requests.get(url, params=params, timeout=timeout)
            response.raise_for_status()
            return response.json()
        except Exception as error:
            last_error = error
            if attempt < 5:
                time.sleep(attempt * 2)
    if last_error is not None:
        raise last_error
    raise RuntimeError("JSON request failed with unknown error")


def _safe_get_csv(url: str, timeout: int = 120) -> pd.DataFrame:
    last_error: Exception | None = None
    for attempt in range(1, 6):
        try:
            response = requests.get(url, timeout=timeout)
            response.raise_for_status()
            return pd.read_csv(StringIO(response.text), low_memory=False)
        except Exception as error:
            last_error = error
            if attempt < 5:
                time.sleep(attempt * 2)
    if last_error is not None:
        raise last_error
    raise RuntimeError("CSV request failed with unknown error")


def download_world_bank_macro() -> Path:
    indicators = {
        "FP.CPI.TOTL.ZG": "inflation_cpi_pct",
        "NY.GDP.MKTP.KD.ZG": "gdp_growth_pct",
        "SP.POP.GROW": "population_growth_pct",
        "SL.UEM.TOTL.ZS": "unemployment_pct",
        "SP.DYN.LE00.IN": "life_expectancy_years",
    }

    all_frames: list[pd.DataFrame] = []
    for indicator_code, indicator_name in indicators.items():
        base_url = f"https://api.worldbank.org/v2/country/all/indicator/{indicator_code}"
        first_page = _safe_get_json(base_url, params={"format": "json", "per_page": 5000, "page": 1}, timeout=120)
        total_pages = int(first_page[0]["pages"])

        rows = first_page[1] or []
        for page in range(2, total_pages + 1):
            payload = _safe_get_json(base_url, params={"format": "json", "per_page": 5000, "page": page}, timeout=120)
            rows.extend(payload[1] or [])

        frame = pd.DataFrame(rows)
        if frame.empty:
            continue

        frame = frame.rename(
            columns={
                "date": "year",
                "value": "value",
            }
        )
        frame = frame[["countryiso3code", "country", "year", "value"]].copy()
        frame["country_name"] = frame["country"].map(lambda value: value.get("value") if isinstance(value, dict) else None)
        frame["indicator_code"] = indicator_code
        frame["indicator_name"] = indicator_name
        frame = frame.drop(columns=["country"])
        all_frames.append(frame)

    world_bank = pd.concat(all_frames, ignore_index=True)
    world_bank["year"] = pd.to_numeric(world_bank["year"], errors="coerce").astype("Int64")
    world_bank = world_bank.dropna(subset=["year"]).sort_values(["countryiso3code", "indicator_code", "year"])

    output_path = RAW_DIR / "world_bank_macro_country_annual.csv"
    world_bank.to_csv(output_path, index=False)
    return output_path


def download_who_flu() -> dict[str, Path]:
    endpoints = {
        "who_flunet_virological_weekly.csv": "https://xmart-api-public.who.int/FLUMART/VIW_FNT?$format=csv",
        "who_fluid_epidemiological_weekly.csv": "https://xmart-api-public.who.int/FLUMART/VIW_FID_EPI?$format=csv",
        "who_flu_metadata.csv": "https://xmart-api-public.who.int/FLUMART/VIW_FLU_METADATA?$format=csv",
    }

    results: dict[str, Path] = {}
    for file_name, url in endpoints.items():
        frame = _safe_get_csv(url)
        output_path = RAW_DIR / file_name
        frame.to_csv(output_path, index=False)
        results[file_name] = output_path

    return results


def _pytrends_with_retries(pytrends: TrendReq, operation: str, retries: int = 5, sleep_seconds: int = 8) -> Any:
    last_error: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            if operation == "interest_over_time":
                return pytrends.interest_over_time()
            if operation == "interest_by_region":
                return pytrends.interest_by_region(resolution="COUNTRY", inc_low_vol=True, inc_geo_code=True)
            raise ValueError(f"Unsupported operation: {operation}")
        except Exception as error:
            last_error = error
            if attempt < retries:
                time.sleep(sleep_seconds * attempt)
    if last_error is not None:
        raise last_error
    raise RuntimeError("Pytrends request failed with unknown error")


def download_google_trends_cough() -> dict[str, Path]:
    pytrends = TrendReq(hl="en-US", tz=0, retries=2, backoff_factor=0.3)

    keyword = "Cough"
    global_path = RAW_DIR / "google_trends_cough_global_weekly.csv"
    country_year_path = RAW_DIR / "google_trends_cough_country_annual_panel.csv"
    topic_path = RAW_DIR / "google_trends_cough_notes.json"

    try:
        pytrends.build_payload([keyword], timeframe="all", geo="")
        global_series = _pytrends_with_retries(pytrends, "interest_over_time")
        global_series = global_series.reset_index().rename(columns={keyword: "cough_index"})
        if "isPartial" in global_series.columns:
            global_series = global_series.drop(columns=["isPartial"])
        global_series.to_csv(global_path, index=False)

        current_year = datetime.utcnow().year
        country_year_rows: list[pd.DataFrame] = []

        for year in range(2004, current_year + 1):
            timeframe = f"{year}-01-01 {year}-12-31"
            pytrends.build_payload([keyword], timeframe=timeframe, geo="")
            country_scores = _pytrends_with_retries(pytrends, "interest_by_region")
            if country_scores is None or country_scores.empty:
                continue

            country_scores = country_scores.reset_index().rename(columns={keyword: "cough_index", "geoName": "country_name", "geoCode": "iso2"})
            if "country_name" not in country_scores.columns:
                country_scores = country_scores.rename(columns={country_scores.columns[0]: "country_name"})
            if "iso2" not in country_scores.columns:
                country_scores["iso2"] = None

            country_scores["year"] = year
            country_year_rows.append(country_scores[["year", "country_name", "iso2", "cough_index"]])

            time.sleep(1.5)

        if country_year_rows:
            country_year_panel = pd.concat(country_year_rows, ignore_index=True)
            country_year_panel.to_csv(country_year_path, index=False)
        else:
            pd.DataFrame(columns=["year", "country_name", "iso2", "cough_index"]).to_csv(country_year_path, index=False)

        topic_info = {
            "keyword": keyword,
            "status": "ok",
            "notes": "Google Trends values are normalized to 0-100 within each query window; annual country panel values are comparable within year, not strictly across years.",
            "generated_at_utc": datetime.utcnow().isoformat(timespec="seconds") + "Z",
        }
    except Exception as error:
        pd.DataFrame(columns=["date", "cough_index"]).to_csv(global_path, index=False)
        pd.DataFrame(columns=["year", "country_name", "iso2", "cough_index"]).to_csv(country_year_path, index=False)
        topic_info = {
            "keyword": keyword,
            "status": "blocked",
            "notes": "Google Trends extraction was blocked by anti-bot/rate-limiting on this run (HTTP 429 or similar). Retry later, slower, with proxy rotation, or manual export from trends.google.com.",
            "error": str(error),
            "generated_at_utc": datetime.utcnow().isoformat(timespec="seconds") + "Z",
        }

    topic_path.write_text(json.dumps(topic_info, indent=2), encoding="utf-8")

    return {
        "global_weekly": global_path,
        "country_annual_panel": country_year_path,
        "notes": topic_path,
    }


def download_sp500_monthly_panel(max_tickers: int = 100) -> dict[str, Path]:
    sp500_seed_tickers = [
        "AAPL", "MSFT", "AMZN", "GOOGL", "GOOG", "META", "NVDA", "BRK-B", "JPM", "V", "MA", "UNH",
        "XOM", "LLY", "JNJ", "PG", "AVGO", "TSLA", "HD", "CVX", "MRK", "PEP", "COST", "ABBV", "KO",
        "MCD", "BAC", "WMT", "PFE", "TMO", "CSCO", "ACN", "ADBE", "NFLX", "ABT", "CRM", "CMCSA", "DHR",
        "NKE", "VZ", "DIS", "TXN", "WFC", "INTC", "PM", "QCOM", "NEE", "LIN", "BMY", "UPS", "RTX", "UNP",
        "LOW", "AMGN", "HON", "ORCL", "MS", "SCHW", "INTU", "SPGI", "AMD", "CAT", "GS", "ISRG", "IBM",
        "BLK", "GE", "SBUX", "AMAT", "MDT", "BKNG", "DE", "T", "GILD", "AXP", "ADP", "PLD", "C", "SYK",
        "ELV", "MO", "LRCX", "TJX", "CB", "MMC", "PGR", "CI", "TMUS", "SO", "ADI", "DUK", "ZTS", "PYPL",
        "SHW", "CSX", "REGN", "VRTX", "APD", "AON", "USB", "HUM", "EMR", "CL", "BDX", "EOG", "ITW", "MCK",
    ]
    tickers = sp500_seed_tickers[:max_tickers]

    monthly_frames: list[pd.DataFrame] = []
    for ticker in tickers:
        try:
            history = yf.Ticker(ticker).history(period="max", interval="1mo", auto_adjust=False)
            if history.empty:
                continue
            history = history.reset_index()
            history["ticker"] = ticker
            monthly_frames.append(history)
            time.sleep(0.1)
        except Exception:
            continue

    panel = pd.concat(monthly_frames, ignore_index=True)
    panel = panel.rename(columns={"Date": "date", "Open": "open", "High": "high", "Low": "low", "Close": "close", "Adj Close": "adj_close", "Volume": "volume"})
    panel["date"] = pd.to_datetime(panel["date"]).dt.date

    panel_path = RAW_DIR / "sp500_monthly_ohlcv_panel.csv"
    panel.to_csv(panel_path, index=False)

    company_meta = pd.DataFrame({"ticker": tickers})
    meta_path = RAW_DIR / "sp500_company_metadata.csv"
    company_meta.to_csv(meta_path, index=False)

    return {
        "prices": panel_path,
        "metadata": meta_path,
    }


def write_manifest(downloaded_files: list[Path]) -> Path:
    manifest = {
        "generated_at_utc": datetime.utcnow().isoformat(timespec="seconds") + "Z",
        "file_count": len(downloaded_files),
        "files": [str(path.relative_to(ROOT_DIR)) for path in downloaded_files],
    }
    path = RAW_DIR / "public_timeseries_manifest.json"
    path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return path


def main() -> None:
    downloaded: list[Path] = []

    downloaded.append(download_world_bank_macro())

    who_files = download_who_flu()
    downloaded.extend(who_files.values())

    trends_files = download_google_trends_cough()
    downloaded.extend(trends_files.values())

    finance_files = download_sp500_monthly_panel(max_tickers=100)
    downloaded.extend(finance_files.values())

    downloaded.append(write_manifest(downloaded))

    print("Downloaded files:")
    for path in downloaded:
        print(f"- {path.relative_to(ROOT_DIR)}")


if __name__ == "__main__":
    main()