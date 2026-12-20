# Enhancing Software Delivery Performance in Monolithic CRM Systems

![GitLab CI](https://img.shields.io/badge/GitLab%20CI-DevSecOps%20Pipeline-FC6D26?logo=gitlab&logoColor=white)
![Kaniko](https://img.shields.io/badge/Kaniko-Daemonless%20Builds-4285F4?logo=googlecloud&logoColor=white)
![Semgrep](https://img.shields.io/badge/SAST-Semgrep-2AC69E?logo=semgrep&logoColor=white)
![Trivy](https://img.shields.io/badge/SCA-Aqua%20Trivy-1904DA?logo=aquasecurity&logoColor=white)
![OWASP ZAP](https://img.shields.io/badge/DAST-OWASP%20ZAP-00549E?logo=owasp&logoColor=white)
![Prometheus](https://img.shields.io/badge/Observability-Prometheus-E6522C?logo=prometheus&logoColor=white)
![Grafana](https://img.shields.io/badge/Dashboards-Grafana-F46800?logo=grafana&logoColor=white)
![AWS EC2](https://img.shields.io/badge/Cloud-AWS%20EC2-FF9900?logo=amazonaws&logoColor=white)
![Odoo 18](https://img.shields.io/badge/Platform-Odoo%2018%20Monolith-714B67?logo=odoo&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)

A **DevSecOps & Site Reliability Engineering (SRE)** architectural case study and reference blueprint demonstrating how modern delivery automation, Shift-Left security, and active observability measurably improve **DORA metrics** in a monolithic **Odoo 18 CRM** system deployed on **AWS EC2**—**without decomposing the monolith into microservices**.

Developed as a **Bachelor of Engineering (B.Eng.) Thesis** (Jade Hochschule Wilhelmshaven / Inatel, 2026).

<p align="center">
  <img src="docs/architecture-strategy.png" alt="DevSecOps & SRE Optimization Strategy Mapped to DORA Metrics" width="820" />
</p>

---

## Executive Results (DORA & Pipeline Impact)

Evaluated via GitLab API telemetry comparing **80 baseline pipeline executions** (~4 months) against **40 optimized pipeline executions** (15-day validation period) alongside operational incident records:

| Metric / Indicator | Legacy Baseline | Refactored Architecture | Impact |
| :--- | :---: | :---: | :---: |
| **Pipeline Success Rate** | `14.8%` *(43.2% failures)* | **`83.3%`** *(6.7% failures)* | **+68.5 pp** reliability |
| **Weekly Integration / Deployment Frequency** | `3.0` / week | **`8.3` / week** | **+176%** |
| **Pipeline Throughput** | `0.98` jobs/min *(10 jobs)* | **`1.26` jobs/min** *(14 jobs)* | **+29%** efficiency *(only +8.5% total duration for +40% jobs)* |
| **App Container Build (`build-develop`)** | `4.26 min` | **`1.63 min`** | **-61%** |
| **Test Image Build (`build-test-image`)** | `5.53 min` | **`2.85 min`** | **-48%** |
| **JS Unit Tests (`test-unit-js`)** | `4.20 min` | **`3.22 min`** | **-23.3%** |
| **Test Image Disk Footprint** | `3.63 GB` | **`3.20 GB`** | **-11.8%** *(-430 MB/build)* |
| **Flaky Test Failures** | `6` incidents | **`0`** | **100% eliminated** |
| **Test Coverage Accuracy** | `82%` *(misleading vanity metric)* | **`74%`** *(accurate)* + **`80%` diff-cover gate** | True multi-module visibility |
| **Deployment Failure Recovery (MTTR Proxy)** | `~150 min` *(manual SSH diagnosis)* | **`53 s`** *(automated rollback)* | Automated self-healing |
| **Change Failure Rate (CFR) Visibility** | `0%` reported *(`16.67%` hidden outages)* | **Active detection** *(30s log check + 50s smoke test)* | Eliminated silent "false-positive" deploys |

---

## Table of Contents

- [Context & Baseline Problem](#context--baseline-problem)
- [Refactored DevSecOps CI/CD Pipeline](#refactored-devsecops-cicd-pipeline)
- [Hardened Infrastructure & SRE Observability Stack](#hardened-infrastructure--sre-observability-stack)
- [Automated Rollback & Synthetic Monitoring](#automated-rollback--synthetic-monitoring)
- [Engineering Pillars (The Three Ways of DevOps)](#engineering-pillars-the-three-ways-of-devops)
- [Security Findings Intercepted](#security-findings-intercepted)
- [Reference Blueprint Structure](#reference-blueprint-structure)
- [Limitations & Future Work](#limitations--future-work)
- [License](#license)

---

## Context & Baseline Problem

The system under study is a containerized **Odoo 18 classical monolith** (Python backend + Owl/XML frontend, Git submodule addons) backed by **PostgreSQL** and hosted on a resource-constrained, multi-tenant **AWS EC2** instance (`2 vCPUs`, `3.8 GiB RAM`, `96 GB` disk) behind a shared standalone **Nginx** reverse proxy.

An audit of the baseline GitLab CI/CD workflow and EC2 deployment uncovered severe delivery, security, and reliability bottlenecks:

- **Pipeline Race Conditions**: Mid-run registry cleanup jobs (`cleanup-after-mr`, `cleanup-before-build`) deleted shared branch image tags while concurrent pipelines were pulling them, causing frequent `manifest unknown` failures.
- **Slow-to-Fail Feedback Loops**: Missing local pre-commit hooks and CI linters caused trivial syntax errors to fail **>9 minutes** into execution—only after building container images.
- **Unoptimized Builds & Test Pyramid Inversion**: Stateless Kaniko builds ran without layer caching (~41% of total pipeline compute), while JS unit tests booted full **Playwright/Chromium** browser automation (`test-unit-js` ran slower than E2E Tours).
- **Flaky Tests & Vanity Coverage**: Timestamp-sorted ORM assertions failed non-deterministically (`6` recorded pipeline breaks), while misconfigured path concatenation skipped submodules and reported an inflated `82%` coverage score.
- **Security Blind Spots**: Semgrep only checked basic frontend XSS (1 backend rule); there was **no SCA** container scanning and **no DAST**; Docker Compose mapped port `8069` directly to the host (bypassing Nginx) and attached PostgreSQL to the external `nginx_network`.
- **Blind Deployments & Reactive Firefighting**: No observability, no smoke tests, and no automated rollback—an Nginx gateway misconfiguration once produced an undetected HTTP 503 outage lasting **~150 minutes** while GitLab reported a green deployment.

---

## Refactored DevSecOps CI/CD Pipeline

The legacy 6-stage script was reengineered into a **9-stage DevSecOps + SRE value stream** (plus a decoupled weekly scheduled DAST stage) using daemonless **Kaniko** builds, multi-layer caching, Shift-Left security gates, and active deployment verification:

```mermaid
flowchart LR
    Commit["Developer Commit<br/>(Local Pre-Commit Hooks:<br/>Ruff · Prettier · YAML/XML)"] --> LINT

    subgraph CI["Continuous Integration (Flow & Fast Feedback)"]
        LINT["1. lint<br/>Ruff · Prettier<br/>Hadolint · Compose Config"] --> SAST["2. security (SAST)<br/>Semgrep Custom<br/>Odoo ORM Rules"]
        SAST --> TEST["3–4. pre-test & test<br/>Pytest + 80% diff-cover<br/>Native HOOT JS · Tours"]
    end

    subgraph BUILD["Build & Supply Chain Security"]
        TEST --> KANIKO["5–6. pre-build & build<br/>Kaniko Daemonless Build<br/>(--cache=true · redo)"]
        KANIKO --> TRIVY["7. image-scan (SCA)<br/>Aqua Trivy + DB Cache<br/>HIGH=Audit · CRITICAL=Fail"]
    end

    subgraph CD["Continuous Deployment & SRE"]
        TRIVY --> DEPLOY["8. deploy<br/>Backup Tag → Compose Up<br/>30s Log Check → Auto-Rollback"]
        DEPLOY --> SMOKE["9. .post (Synthetic)<br/>Playwright Smoke Test<br/>(Screenshot Artifact on Fail)"]
    end

    SCHED["Weekly Scheduled Trigger<br/>($RUN_DAST == true)"] -.-> DAST["dast (Ephemeral)<br/>GitLab Services (DB + Odoo)<br/>OWASP ZAP Active Scan"]
```

---

## Hardened Infrastructure & SRE Observability Stack

To enforce **Defense in Depth** and implement the **SRE Four Golden Signals** (*Latency, Traffic, Errors, Saturation*) without exposing internal services, the EC2 Docker Compose topology was segmented into three dedicated networks:

```mermaid
flowchart TB
    Internet(("Client Traffic<br/>HTTPS")) --> NGINX

    subgraph External["nginx_network (Ingress Zone)"]
        NGINX["Standalone Nginx<br/>Reverse Proxy"]
        LOGEXP["nginx-log-exporter<br/>(Reads /nginx/logs :ro)"]
    end

    subgraph Backend["odoo-network (Internal App & Data Zone)"]
        WEB["Odoo 18 Monolith<br/>(crm-web-1)<br/>Port 8069 NOT Host-Mapped<br/>+ odoo-addon-prometheus_exporter"]
        DB[("PostgreSQL<br/>(crm-db-1)<br/>Isolated — No Proxy Access")]
    end

    subgraph Monitoring["monitoring-network (Isolated Telemetry Zone)"]
        PROM["Prometheus v2.51.0<br/>30d TSDB Retention<br/>(Internal Only)"]
        NODEEXP["node-exporter v1.8.1<br/>(Host CPU, RAM, /var Disk)"]
        GRAFANA["Grafana 12.4.2<br/>Golden Signals Dashboards<br/>& 3m SLO Alerts"]
    end

    NGINX -- "Proxy Pass :8069" --> WEB
    WEB <--> DB
    PROM -- "Scrape App Errors & Metrics" --> WEB
    PROM -- "Scrape RPS & Latency" --> LOGEXP
    PROM -- "Scrape Host Saturation" --> NODEEXP
    GRAFANA -- "PromQL Queries" --> PROM
```

### Calibrated Internal Technical SLOs (Grafana Alerting)

Alerting thresholds were calibrated to the `2 vCPU` EC2 host with a **3-minute evaluation grace window** (`Pending` → `Firing`) to filter transient spikes while catching sustained degradations:

| Golden Signal | Service Level Indicator (SLI) | Internal SLO Target | Alert Trigger |
| :--- | :--- | :--- | :--- |
| **Saturation** | Host CPU Load (`node_load1`) | `< 1.5` *(75% of 2 vCPUs)* | `> 1.5` for `3 min` |
| **Latency** | Mean Nginx Response Time | `< 500 ms` | `> 0.5 s` for `3 min` |
| **Errors** | Internal Odoo System Errors | `0` unhandled exceptions | `Count > 0` for `3 min` |

---

## Automated Rollback & Synthetic Monitoring

Deployment safety combines **white-box internal inspection** with **black-box synthetic verification**:

```mermaid
flowchart TD
    A["Tag current running image as :backup-stable"] --> B["docker compose pull && up -d"]
    B --> C["Wait 30s Odoo initialization window"]
    C --> D{"White-Box Check:<br/>'Traceback' in docker logs?"}
    D -- "Yes (Fatal Crash)" --> E["Retag :backup-stable → active tag<br/>docker compose up -d"]
    E --> F["Service restored in 53s<br/>Job fails (exit 1)"]
    D -- "No" --> G["Run .post Playwright Smoke Test<br/>against live HTTPS URL"]
    G --> H{"HTTP 200 &<br/>Login UI Healthy?"}
    H -- "No (e.g. HTTP 502/503)" --> I["Capture smoke_test_error.png<br/>Upload CI Artifact (~50s detection)"]
    H -- "Yes" --> J["Release Verified ✓<br/>Continuous Prometheus/Grafana Monitoring"]
```

---

## Engineering Pillars (The Three Ways of DevOps)

### 1. Continuous Integration — Flow & Fast Feedback *(1st & 2nd Ways)*
- **Eliminated Race Conditions**: Removed destructive mid-pipeline `cleanup-after-mr` and `cleanup-before-build` jobs, delegating artifact retention to registry lifecycle policies.
- **Shift-Left Quality Gates**: Deployed decentralized `.pre-commit-config.yaml` hooks across submodules and added a first-stage CI `lint` gate (`ruff`, `prettier`, `hadolint`, `docker compose config -q`).
- **Deterministic Unit Testing**: Replaced heavy Playwright orchestration in `test-unit-js` with Odoo's native **HOOT** runner (`-23.3%` duration) and fixed non-deterministic Python ORM assertions by sorting records by descending auto-incremented primary key (`id`) instead of second-precision timestamps (`6 → 0` flaky failures).
- **Accurate Coverage & `diff-cover`**: Corrected `pytest --cov` paths across all custom submodules (replacing the `82%` vanity metric with an accurate `74%` baseline) and enforced **`--fail-under=80`** on newly modified lines via `diff-cover`.
- **Multi-Layer Caching**: Enabled Kaniko remote layer caching (`--cache=true --snapshot-mode=redo`) plus GitLab CI caches for pip, npm, and Trivy vulnerability databases—cutting container builds by **48–61%**.

### 2. Continuous Security — Shift-Left Defense in Depth *(2nd Way)*
- **Deep SAST (`Semgrep`)**: Added three Odoo-specific backend policies blocking `cr.execute()` SQL injection concatenation/f-strings, unsafe `eval()`/`exec()` RCE patterns, and hardcoded credentials.
- **Container SCA (`Aqua Trivy`)**: Integrated cached image scanning exporting native GitLab Container Scanning MR reports (`HIGH` = non-blocking audit; `CRITICAL` = fail-fast gate).
- **Scheduled Ephemeral DAST (`OWASP ZAP`)**: Decoupled active dynamic scanning (15-min AJAX spider + 85-min active scan) into a weekly scheduled job spinning up an isolated PostgreSQL + Odoo topology via `FF_NETWORK_PER_BUILD` so developer feedback loops remain fast.
- **Infrastructure Hardening**: Removed direct host port `8069` mapping and isolated PostgreSQL strictly within `odoo-network`.

### 3. Continuous Deployment & SRE — Resilience & Observability *(3rd Way)*
- **Container & Host Hygiene**: Stripped OS compilers (`build-essential`, `libxml2-dev`, `libxslt1-dev`, `zlib1g-dev`) from the production Dockerfile, decoupled Playwright from the test image (`-430 MB` / `-11.8%`), and automated weekly host garbage collection (`docker image prune --filter "until=168h"`).
- **Two-Phase Observability**: Progressed from lightweight cron-based Golden Signal CSV extraction + SSH MOTD health summaries (`sre/scripts/`) to full real-time **Prometheus + Grafana** dashboards with SLO alerting.
- **Self-Healing Rollouts**: Automated `backup-stable` tagging, 30-second white-box log inspection (`53s` verified rollback on fatal Python exception), and `.post` Playwright synthetic smoke tests (`~50s` HTTP 502 gateway detection with screenshot artifacts).

---

## Security Findings Intercepted

During validation, the new security gates caught real vulnerabilities across every layer of the stack:

| Layer | Tool | Real Finding Intercepted | Action Taken |
| :--- | :--- | :--- | :--- |
| **Source Code (SAST)** | Semgrep | Hardcoded credentials in a developer commit | Blocked merge; enforced environment variable injection |
| **Container OS (SCA)** | Aqua Trivy | `HIGH`-severity CVEs in `linux-libc-dev` pulled via `build-essential` | Stripped build compilers from `Dockerfile.prod`; CVEs eliminated |
| **Network (IaC)** | Compose Audit | Direct host port `8069` bypass & DB attached to `nginx_network` | Removed port mapping; isolated DB in internal `odoo-network` |
| **Runtime (DAST)** | OWASP ZAP | Missing `Content-Security-Policy` (CSP) HTTP response header | Surfaced proxy-level XSS exposure invisible to static scanners |

---

## Reference Blueprint Structure

All configurations below are **reusable reference implementations** derived from the refactored architecture:

```text
.
├── docs/
│   └── architecture-strategy.png         # DevSecOps/SRE strategy mapped to DORA metrics
├── ci/
│   ├── gitlab-ci.reference.yml           # 9-stage DevSecOps + SRE GitLab CI blueprint
│   └── pre-commit-config.reference.yaml  # Decentralized Shift-Left local quality hooks
├── security/
│   └── semgrep-odoo-rules.yml            # Custom SAST rules (XSS, ORM SQLi, RCE, secrets)
├── docker/
│   ├── Dockerfile.prod                   # Hardened production Odoo 18 + Prometheus exporter
│   └── Dockerfile.test                   # Optimized CI test-suite image (-11.8% footprint)
├── infrastructure/
│   └── docker-compose.hardened.yml       # Segmented EC2 Compose stack + Prometheus/Grafana
├── sre/
│   └── scripts/
│       ├── collect_slo_metrics.sh        # Daily Nginx/host Golden Signals CSV collector
│       ├── motd_health.sh                # SSH login server health status banner
│       └── docker_gc.sh                  # Automated weekly Docker image garbage collector
├── LICENSE
└── README.md
```

---

## Limitations & Future Work

### Scope & Methodological Boundaries
- **Pre-Production Scope**: Evaluated in a staging/pre-production environment (80 baseline vs. 40 optimized runs over a 15-day validation period); CFR and MTTR were assessed using incident records and controlled operational proxies rather than long-term production traffic.
- **DAST & Outbound Network Constraints**: Weekly ZAP scans covered unauthenticated/session-injected routes outside interactive SSO flows, while outbound network policies restricted Grafana alerting to local webhooks.

### Roadmap
- **Error Budgets & SLAs**: Formalize SLOs into error budgets that automatically gate risky feature releases when reliability thresholds are exhausted.
- **Infrastructure as Code (Terraform)**: Declaratively provision EC2 compute, VPC/security groups, and secrets management alongside application code.
- **GitOps Reconciliation**: Transition from SSH push-based deploys to a pull-based GitOps loop so CI runners no longer hold direct server credentials.
- **AIOps Anomaly Detection**: Extend Prometheus time-series telemetry with predictive anomaly detection to preempt resource saturation.

---

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
