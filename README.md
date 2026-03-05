# General Tests Repository

A flexible, organized repository for exploring, prototyping, and testing code implementations and data pipelines using Python and R before integrating them into production projects.

## Overview

This repository serves as a sandbox environment for:
- **Code Experimentation**: Test new algorithms, libraries, and approaches
- **Pipeline Development**: Prototype data processing and analysis pipelines
- **Data Exploration**: Work with various data sources in isolation
- **Cross-language Testing**: Compare and validate implementations in both Python and R
- **Documentation**: Keep records of successful patterns and lessons learned

---

## Repository Structure

```
general-tests-repo/
├── python/                 # Python experiments and code
│   ├── tests/             # Python unit tests
│   ├── modules/           # Reusable Python modules
│   └── experiments/       # One-off explorations
├── r/                     # R experiments and code
│   ├── tests/             # R unit tests
│   ├── modules/           # Reusable R functions/packages
│   └── experiments/       # One-off explorations
├── data/                  # Data files
│   ├── raw/              # Original, immutable data sources
│   └── processed/        # Cleaned, transformed data
├── notebooks/            # Jupyter & R Markdown notebooks
├── pipelines/            # Full pipeline implementations
├── tests/                # Integration and cross-language tests
├── docs/                 # Documentation and learnings
└── [config files]        # Dependencies, settings, CI/CD
```

### Directory Guidelines

#### `python/`
- **`tests/`**: Unit tests for Python scripts (pytest)
- **`modules/`**: Reusable utilities to be imported
- **`experiments/`**: Exploratory scripts (can be messy)
- Use virtual environments (venv or conda)

#### `r/`
- **`tests/`**: Unit tests for R functions (testthat)
- **`modules/`**: Reusable functions (source-able)
- **`experiments/`**: Exploratory R scripts
- Consider using renv for reproducibility

#### `data/`
- **`raw/`**: Never modify these files - they're your source of truth
- **`processed/`**: Output from your pipelines (can be regenerated)
- Use descriptive names with timestamps when versioning

#### `notebooks/`
- Jupyter notebooks (.ipynb) for Python
- R Markdown files (.Rmd) for R
- Use clear naming: `YYYY-MM-DD_analysis_name.ipynb`
- Good for documentation and exploratory analysis

#### `pipelines/`
- Complete, reproducible end-to-end pipelines
- Can be Python scripts, R scripts, or orchestrated (Makefile, DAG)
- Each pipeline should have clear inputs/outputs
- Example: `etl_pipeline.py`, `ml_workflow.R`

#### `tests/`
- Integration tests
- Cross-language validation tests
- Data quality checks

#### `docs/`
- Architecture decisions
- Patterns that worked well
- Failed experiments (lessons learned)
- Data source documentation
- API notes for external services

---

## Organizational Ideas

### 1. **Experiment Tagging System**
Create subfolders within experiments by topic or goal:
```
python/experiments/
├── nlp_exploration/
├── time_series_testing/
├── data_validation/
└── api_integration/
```

### 2. **Naming Conventions**
- Experiments: `<date>_<topic>_<brief_desc>.py`
- Notebooks: `YYYY-MM-DD_<topic>_analysis.ipynb`
- Data files: `<source>_<date>_<version>.csv`
- Pipelines: `<process_name>_pipeline.<ext>`

### 3. **Status Tracking**
Use simple README files in directories to track status:
```markdown
# Time Series Experiments

## Completed
- ARIMA vs Prophet comparison ✓
- Seasonal decomposition ✓

## In Progress
- LSTM forecasting model

## TODO
- Multivariate ARIMA testing
```

### 4. **Data Source Documentation**
Create `DATA_SOURCES.md` in `data/` with:
- Source name and URL/API endpoint
- Download date and method
- Schema/column descriptions
- Data quality notes
- Refresh frequency

### 5. **Pipeline Organization**
Group related pipelines:
```
pipelines/
├── etl/
│   ├── csv_to_parquet.py
│   ├── api_ingestion.py
│   └── validation.py
├── ml/
│   ├── preprocessing.py
│   ├── model_training.py
│   └── evaluation.py
└── reporting/
    └── metrics_digest.R
```

### 6. **Configuration Management**
Create a `.env.example` file showing required environment variables:
```
API_KEY=your_key_here
DATA_PATH=/Users/alvaroaguado/general-tests-repo/data
DB_HOST=localhost
```

### 7. **Development Workflow**
1. Create feature branch: `git checkout -b exp/new-idea`
2. Work in isolated directories (exp year-month)
3. Document findings in docs/
4. Commit with clear messages
5. Merge successful patterns back to main

### 8. **Logging & Debugging**
- Use logging module in Python (not print statements)
- Use logger in R (futile.logger or similar)
- Store logs in a `logs/` directory (add to .gitignore)

### 9. **Dependencies Management**
**Python**: 
- `requirements.txt` for pip
- `environment.yml` for conda
- Consider pinning versions for reproducibility

**R**:
- `renv.lock` for package management
- Document base R version requirements

### 10. **Success Pattern Library**
Create `docs/PATTERNS.md` documenting:
- Working solutions to common problems
- Performance-tested approaches
- Code snippets for quick reuse
- Links to successful experiments

---

## Quick Start

### Python Environment
```bash
cd python
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### R Environment
```R
# In R console
setwd("r")
# Install renv if needed
# install.packages("renv")
# renv::restore()  # Restore packages from renv.lock
```

### Running Tests
```bash
# Python tests
pytest python/tests/

# R tests
R CMD check r/
# or in R: devtools::test("r/")
```

### Download Public Time Series Data
```bash
cd /Users/alvaroaguado/repos/general-tests-repo
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python pipelines/download_public_timeseries.py
```

This pipeline writes raw files into `data/raw/` and updates a manifest at
`data/raw/public_timeseries_manifest.json`.

---

## Best Practices

✅ **DO**
- Commit frequently with clear messages
- Document assumptions in your code
- Use version control for all code
- Test before "graduating" to production
- Clean up old experiments periodically
- Document failures (valuable learning!)

❌ **DON'T**
- Commit data files to git (use .gitignore)
- Leave long-running experiments without timestamps
- Mix multiple unrelated ideas in one script
- Forget to document your data sources
- Push credentials or API keys
- Ignore error messages during prototyping

---

## Tools & Technologies

**Suggested Tools**:
- **Python**: pandas, numpy, scikit-learn, pytest, jupyter
- **R**: tidyverse, data.table, ggplot2, testthat
- **Data**: CSV, Parquet, SQLite, JSON
- **Version Control**: Git + GitHub
- **Orchestration**: GNU Make, Python scripts, or dbt

---

## Common Workflows

### Testing a New Library
```
1. Create python/experiments/lib_name_exploration/
2. Install library in virtual environment
3. Write small examples in notebook
4. Create reusable module if successful
5. Document findings in docs/
```

### Processing a New Data Source
```
1. Download to data/raw/ with timestamp
2. Create exploratory notebook
3. Build pipeline script in pipelines/
4. Test with processed output
5. Document schema in docs/DATA_SOURCES.md
```

### Comparing Python vs R
```
1. Implement in python/experiments/
2. Implement in r/experiments/
3. Create validation tests in tests/
4. Document results in docs/COMPARISONS.md
5. Keep best implementation
```

---

## Maintenance

- Review and archive old experiments monthly
- Update dependency files after adding packages
- Clean logs directory regularly
- Keep README updated with new patterns
- Remove sensitive data before committing

---

## Notes

This repository is meant to be messy, iterative, and experimental. The goal is to learn quickly, test ideas safely, and identify successful patterns for production use.

**Happy experimenting!** 🚀
