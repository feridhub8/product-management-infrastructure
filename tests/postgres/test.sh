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

if [ "$failures" -gt 0 ]; then
	echo "$failures check(s) failed"
	exit 1
fi
echo "All checks passed"
