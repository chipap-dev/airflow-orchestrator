# Custom Airflow image with Mareas' and Lanchas' data-layer dependencies
# baked in. One image serves both projects - see docker-compose.yaml for
# how each project's code/credentials get mounted in on top of it.
#
# The scheduler/worker containers run Linux, but any project's .venv
# created on Windows has binaries that aren't executable inside the
# container. Baking the deps into the image (instead of relying on any host
# venv) avoids that mismatch entirely.
FROM apache/airflow:3.3.0

# Build context is the parent directory (see docker-compose.yaml) so both
# repos are reachable without duplicating their files here.
COPY mareas_repo/requirements_mareas.txt mareas_repo/requirements_data.txt /tmp/mareas-requirements/
COPY lanchas_repo/requirements_lanchas.txt lanchas_repo/requirements_data.txt /tmp/lanchas-requirements/

USER airflow
RUN pip install --no-cache-dir \
    -r /tmp/mareas-requirements/requirements_mareas.txt \
    -r /tmp/mareas-requirements/requirements_data.txt \
    -r /tmp/lanchas-requirements/requirements_lanchas.txt \
    -r /tmp/lanchas-requirements/requirements_data.txt
