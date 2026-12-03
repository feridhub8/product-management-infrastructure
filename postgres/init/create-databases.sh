#!/bin/sh
# Creates the service databases and their login roles. Safe to run on every start:
# existing roles and databases are kept, and role passwords are reset from .env.
# Runs inside the postgres-init container; credentials come from postgres/.env.

set -eu

HOST=postgres
PORT=5432

provision() {
	role="$1"
	password="$2"

	if [ -z "$password" ]; then
		echo "Password for role $role is empty; set it in postgres/.env" >&2
		exit 1
	fi

	PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$HOST" -p "$PORT" -U "$POSTGRES_USER" -d postgres \
		-v ON_ERROR_STOP=1 -q -v role="$role" -v pw="$password" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN', :'role')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'role')\gexec
SELECT format('ALTER ROLE %I WITH LOGIN PASSWORD %L', :'role', :'pw')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', :'role', :'role')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'role')\gexec
SELECT format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', :'role')\gexec
SQL

	echo "Provisioned database and role $role"
}

provision catalog "${CATALOG_DB_PASSWORD:-}"
provision catalogDev "${CATALOG_DEV_DB_PASSWORD:-}"
