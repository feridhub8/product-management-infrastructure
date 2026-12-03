#!/bin/sh
# Checks the PostgreSQL server against the infrastructure-postgresql spec.
# Runs inside the postgres-tests container; credentials come from postgres/.env.

HOST=postgres
PORT=5432
failures=0

pass() { echo "PASS $1"; }
fail() { echo "FAIL $1: $2"; failures=$((failures + 1)); }

query() {
	PGPASSWORD="$1" psql -h "$HOST" -p "$PORT" -U "$POSTGRES_USER" -d postgres -tAc "$2"
}

# Scenario: Client connects with the configured credentials
result=$(query "$POSTGRES_PASSWORD" "SELECT 1" 2>&1)
if [ "$result" = "1" ]; then
	pass connects_with_configured_credentials
else
	fail connects_with_configured_credentials "expected 1, got: $result"
fi

# Scenario: Client connects with a wrong password
if output=$(query "${POSTGRES_PASSWORD}-wrong" "SELECT 1" 2>&1); then
	fail rejects_wrong_password "connection with a wrong password succeeded"
elif echo "$output" | grep -q "password authentication failed"; then
	pass rejects_wrong_password
else
	fail rejects_wrong_password "unexpected error: $output"
fi

# Scenario: Client reads the server version
version=$(query "$POSTGRES_PASSWORD" "SHOW server_version_num" 2>&1)
if [ "$version" -ge 180000 ] 2>/dev/null && [ "$version" -lt 190000 ]; then
	pass runs_postgresql_18
else
	fail runs_postgresql_18 "expected 18xxxx, got: $version"
fi

connect_as() {
	PGPASSWORD="$2" psql -h "$HOST" -p "$PORT" -U "$1" -d "$3" -tAc "$4"
}

# Scenario: Prod role connects to the prod database
result=$(connect_as catalog "$CATALOG_DB_PASSWORD" catalog "SELECT current_database()" 2>&1)
if [ "$result" = "catalog" ]; then
	pass catalog_role_connects_to_catalog
else
	fail catalog_role_connects_to_catalog "expected catalog, got: $result"
fi

# Scenario: Dev role connects to the dev database
result=$(connect_as catalogDev "$CATALOG_DEV_DB_PASSWORD" catalogDev "SELECT current_database()" 2>&1)
if [ "$result" = "catalogDev" ]; then
	pass catalog_dev_role_connects_to_catalog_dev
else
	fail catalog_dev_role_connects_to_catalog_dev "expected catalogDev, got: $result"
fi

# Scenario: Dev role is refused by the prod database
if output=$(connect_as catalogDev "$CATALOG_DEV_DB_PASSWORD" catalog "SELECT 1" 2>&1); then
	fail catalog_dev_role_refused_by_catalog "catalogDev connected to catalog"
elif echo "$output" | grep -q 'permission denied for database "catalog"'; then
	pass catalog_dev_role_refused_by_catalog
else
	fail catalog_dev_role_refused_by_catalog "unexpected error: $output"
fi

# Scenario: Provisioning runs again
if output=$(sh /init/create-databases.sh 2>&1); then
	count=$(query "$POSTGRES_PASSWORD" "SELECT count(*) FROM pg_database WHERE datname IN ('catalog', 'catalogDev')" 2>&1)
	if [ "$count" = "2" ]; then
		pass provisioning_is_idempotent
	else
		fail provisioning_is_idempotent "expected 2 databases, got: $count"
	fi
else
	fail provisioning_is_idempotent "second run failed: $output"
fi

if [ "$failures" -gt 0 ]; then
	echo "$failures check(s) failed"
	exit 1
fi
echo "All checks passed"
