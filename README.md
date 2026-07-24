# Airflow Orchestrator - Shared Data Pipeline Engine

The Airflow stack that orchestrates the BigQuery/dbt data layer for
chipap_net's Django apps. It carries no business logic of its own: it
mounts each app's repo as a volume and runs that app's own management
commands and dbt project via `BashOperator`.

**One engine, N projects mounted on top of it - not a stack per project.**

---

## Stack

Apache Airflow 3.3.0 (CeleryExecutor) · Postgres 16 · Redis 7.2 · Docker

---

## What it does

- Runs DAGs versioned in each app's own repo
  (`<project>_repo/airflow_dags/<project>_dag.py`) - this repo ships none
  of its own
- One custom image (`Dockerfile` on `apache/airflow:3.3.0`) bakes in
  every project's data-layer dependencies, so no project needs its own
  Airflow install
- Mounts each project's code and credentials as a volume (`/opt/<project>`),
  never its Python environment - keeps host-built venvs out of the
  Linux containers
- `scripts/sync_dags.sh` puts each project's DAG where the scheduler
  looks for it, symlinking where possible
- Credentials go in as plain environment variables per task
  (`GOOGLE_APPLICATION_CREDENTIALS`), no Airflow Connections - both DAGs
  are `BashOperator`-only, so there's nothing that needs one
- Live today: [mareas](https://github.com/chipap-dev/mareas) (`mareas_dag`,
  `@daily`) and [lanchas](https://github.com/chipap-dev/lanchas)
  (`lanchas_dag`, `@monthly`)

---

## Screenshots

![Successful run of the lanchas_dag DAG in Airflow](img/lanchas_dag_exitoso.png)

![Successful run of the mareas_dag DAG in Airflow](img/mareas_dag_exitoso.png)

---

## Architecture

```
airflow_repo/
├── Dockerfile            # apache/airflow:3.3.0 + every project's requirements*.txt
├── docker-compose.yaml   # apiserver, scheduler, dag-processor, worker, triggerer,
│                         #   postgres (metadata), redis, + one DB per project that needs one
├── scripts/sync_dags.sh  # syncs each project's DAG into dags/
├── dags/                 # synced DAGs land here - source of truth is each project's repo
├── config/airflow.cfg
├── plugins/
└── logs/
```

Sibling repos this engine mounts (not part of this repo):

```
workspace/
├── airflow_repo/     # this repo
├── mareas_repo/      # -> /opt/mareas   (mareas_dag.py, dbt_mareas/, secrets/)
└── lanchas_repo/     # -> /opt/lanchas  (lanchas_dag.py, dbt_lanchas/, secrets/, own db)
```

Both the build context and the project volumes are relative paths one
level up - the three repos need to live side by side for this to build.

See [lanchas](https://github.com/chipap-dev/lanchas#data-pipeline) and
[mareas](https://github.com/chipap-dev/mareas#data-pipeline) for what
each DAG actually runs and why.

---

## Extending it

Adding a third project touches four things, all mechanical:

- `Dockerfile` - one more `COPY` + `pip install -r` for its requirements
- `docker-compose.yaml` - one more `../<project>_repo:/opt/<project>`
  volume, plus a DB service if it needs its own
- `scripts/sync_dags.sh` - one more entry in the `PROJECT_DAGS` table
- The new project's own repo owns its DAG - nothing to write here

No new image, no new compose file, no new Airflow install.

---

## Running it locally

Requirements: Docker, plus `mareas_repo` and `lanchas_repo` cloned as
siblings (each with its own `secrets/gcp-key.json` - see their READMEs).

```bash
git clone https://github.com/chipap-dev/airflow-orchestrator.git airflow_repo
cd airflow_repo
```

`.env` (git-ignored):

```
AIRFLOW_UID=50000
FERNET_KEY=<generate one below>
```

```bash
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
```

Build and start:

```bash
docker compose build
docker compose up -d
scripts/sync_dags.sh
```

Open [http://localhost:8080](http://localhost:8080) - login `airflow` /
`airflow`. Both DAGs start paused; unpause and trigger from the UI, or:

```bash
docker compose exec airflow-worker airflow dags trigger lanchas_dag
docker compose exec airflow-worker airflow dags trigger mareas_dag
```

```bash
docker compose exec airflow-worker airflow dags list-import-errors
```

should come back empty. To reset everything:

```bash
docker compose down -v
```

---

Built by [Claudia Cáceres](https://chipap.net) · [LinkedIn](https://linkedin.com/in/claudiacaceresv) · Buenos Aires, Argentina
