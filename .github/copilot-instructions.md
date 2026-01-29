# Copilot Instructions for python_automation

## Codebase Overview

This is a **multi-purpose Python automation and learning project** organized into specialized modules for cloud infrastructure, data processing, and educational examples:

- **Root Level**: Service automation scripts (MySQL, GitHub API, Kubernetes)
- **Org_Automation/**: REST API endpoint testing and data structure comparison
- **Python/**: Standalone utilities—web scraping, email, OTP generation, QR codes, news classification
- **Python-Speech/**: Multimedia processing—PDF text extraction with text-to-speech synthesis

## Architecture & Key Patterns

### 1. **Utility-Based Organization**
Each module is self-contained with functions solving a specific domain problem. Scripts favor function-based execution with minimal class usage (except learning examples like `SCRAPE_WEBSITE_WORKING.py` and `Python_Cars_class.py`).

**Key Files**:
- [DB_Automation.py](DB_Automation.py): MySQL CRUD with sorting via lambda functions
- [Github.py](Github.py): GitHub REST API wrapper with branch data extraction
- [kubernetes_Access.py](kubernetes_Access.py): K8s pod listing, CSV export, pandas DataFrame import

### 2. **External Service Integration**
Multiple services accessed via Python libraries with consistent error patterns:
- **MySQL**: `mysql.connector` with try/except for connection errors; dictionary cursor for column access
- **GitHub API**: `requests` library with PAT auth in headers; JSON parsing after status check
- **Kubernetes**: `kubernetes.client` with config loading from `~/.kube/config`; v1 API for pods
- **Generic REST APIs**: `requests.get()` with `timeout=10`; JSON responses validated before parsing

**Critical pattern**: Always validate `response.status_code == 200` before calling `.json()` (see [Org_Automation/Endpoint_Hit.py](Org_Automation/Endpoint_Hit.py#L14)).

### 3. **Data Processing Pipeline**
Standard ETL pattern: fetch → dict/list → CSV → pandas → output
- **Fetch**: API responses, database queries, or file reads
- **Transform**: List comprehensions, lambda sorting, dictionary building
- **Output**: CSV with explicit headers via `csv.DictWriter`, pandas DataFrame analysis, console print

**Example**: [kubernetes_Access.py](kubernetes_Access.py#L26) builds pod_data dict list → [write_data_to_csv()](kubernetes_Access.py#L37) with explicit fieldnames → [read_data_from_csv()](kubernetes_Access.py#L46) into DataFrame.

### 4. **Error Handling Approach**
Practical, not defensive—uses try/except for:
- Database connection failures: `mysql.connector.Error`
- API timeouts: `requests.exceptions.Timeout` (logged, not halted)
- Config loading: Kubernetes kubeconfig missing triggers `exit(1)`
- Status validation happens inline, not wrapped (if/else pattern preferred)

## Developer Workflows

### Running Scripts
All scripts execute directly with `if __name__ == "__main__"` blocks:
```powershell
cd e:\pythonprograms\python_automation
python DB_Automation.py
python kubernetes_Access.py
python Python\SCRAPE_WEBSITE_WORKING.py
```

### Adding New Automation
1. Create `.py` file in appropriate directory (root for services, `Python/` for one-offs)
2. Define reusable functions (connection, data fetch, transform, output)
3. Hardcode configuration placeholders with UPPERCASE names (`host`, `user`, `database`)
4. Implement `main()` function that orchestrates the pipeline
5. Add try/except only for external service calls (DB, API, file I/O)

### Configuration Approach
All sensitive values are hardcoded placeholders—**replace before execution**:
- DB: `host='localhost'`, `user='root'`, `password='yourpassword'`, `database='yourdatabase'`
- GitHub: `owner='your-username'`, `repo='your-repo'`, `headers={'Authorization': 'token your-github-token'}`
- Kubernetes: Path to kubeconfig assumed at `~/.kube/config`

## Project-Specific Conventions

1. **File Naming**: UPPERCASE_WITH_UNDERSCORES (e.g., `OTP_VERIFICATION.py`, `SCRAPE_WEBSITE_WORKING.py`, `NEWS.py`)
2. **CSV I/O**: Write with `csv.DictWriter(file, fieldnames=headers)` after `open(filename, mode='w', newline='')`; read with `pd.read_csv()`
3. **API Status Checks**: Validate `response.status_code == 200` before `.json()` call; print status if not 200
4. **API Timeouts**: Include `timeout=10` in all `requests.get()` calls; catch `requests.exceptions.Timeout` and log
5. **Data Structures**: Prefer list of dicts for CSV-bound data; sort with `sorted(data, key=lambda x: x['column_name'])`
6. **Dictionary Cursor**: MySQL operations use `dictionary=True` for named column access

## Common Import Patterns

```python
# External services
import requests
import mysql.connector
from kubernetes import client, config

# Data processing
import pandas as pd
import numpy as np
import csv

# Utilities
import json
import logging
from socket import timeout
```

## Integration Points to Know

- **Kubernetes**: Requires kubeconfig at `~/.kube/config` or in-cluster auth
- **GitHub**: Uses PAT (Personal Access Token) in headers for higher rate limits
- **MySQL**: Expects local/remote MySQL server with credentials
- **CSV I/O**: Use binary mode `'rb'` for reading, text mode `'w'` with `newline=''` for writing

## When Adding Code

- Keep functions to single responsibilities (separate fetch, transform, output functions)
- Use `cursor.close()` and `connection.close()` in finally blocks for database cleanup
- Validate status codes inline (if/else), not with assert
- Use meaningful variable names: `pod_data` not `data`, `branch_names` not `result`
- Log errors to stderr with `logging` module for failures that don't halt execution
- Document API endpoints used (e.g., comment: `# https://api.github.com/repos/{owner}/{repo}/branches`)
