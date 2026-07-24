#!/usr/bin/env bash
# Puts each project's DAG where Airflow's dag-processor looks for it
# (airflow_repo/dags/), without duplicating it as tracked source: prefers a
# symlink, falls back to a plain copy if the environment doesn't support
# symlinks (common on Windows without dev-mode/admin rights).
#
# Usage:
#   scripts/sync_dags.sh              # sync all known projects
#   scripts/sync_dags.sh mareas       # sync a single project
#
# Re-run this after editing a project's airflow_dags/<project>_dag.py if the
# fallback copy path was used.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AIRFLOW_REPO_DIR="$(dirname "$SCRIPT_DIR")"

# Known projects: repo directory name -> dag filename (both follow the same
# <project>_repo / <project>_dag.py convention, but kept explicit in case
# that ever changes for a given project).
declare -A PROJECT_DAGS=(
    [mareas]=mareas_dag.py
    [lanchas]=lanchas_dag.py
)

sync_project() {
    local project="$1"
    local dag_file="${PROJECT_DAGS[$project]}"
    local repo_dir
    repo_dir="$(cd "$AIRFLOW_REPO_DIR/../${project}_repo" && pwd)"

    local src="$repo_dir/airflow_dags/$dag_file"
    local dest="$AIRFLOW_REPO_DIR/dags/$dag_file"

    rm -f "$dest"

    # On Windows, Git Bash's `ln -s` can exit 0 while silently falling back to
    # a real copy (MSYS emulation) when the process lacks symlink privileges
    # (no Developer Mode / not elevated) - so the exit code alone can't be
    # trusted, we verify the result is an actual symlink afterwards.
    ln -s "$src" "$dest" 2>/dev/null || true

    if [ -L "$dest" ]; then
        echo "Symlinked $dest -> $src"
    else
        cp "$src" "$dest"
        echo "Copied $src -> $dest (symlink not supported here; re-run this script after editing the DAG)"
    fi
}

if [ "$#" -gt 0 ]; then
    for project in "$@"; do
        if [ -z "${PROJECT_DAGS[$project]+x}" ]; then
            echo "Unknown project: $project (known: ${!PROJECT_DAGS[*]})" >&2
            exit 1
        fi
        sync_project "$project"
    done
else
    for project in "${!PROJECT_DAGS[@]}"; do
        sync_project "$project"
    done
fi
