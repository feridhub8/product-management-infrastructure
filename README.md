# product-management-infrastructure

Shared infrastructure tools for the product-management project.

Specs and changes for this repository live in the `product-management-specs` repository.

## Tools

| Tool | Folder | From the host | From containers |
|---|---|---|---|
| PostgreSQL 18 | `postgres/` | `localhost:5432` | `postgres:5432` |

## Docker network

Every machine that runs the containers needs the shared Docker network. Create it once:

```bash
docker network create product-management_network
```

## Configuration

Each tool folder has a `.env.example` that lists the keys the tool needs. Copy it to `.env` in the same folder and fill in the values. Never commit a `.env` file.

- `postgres/.env`: `POSTGRES_USER` and `POSTGRES_PASSWORD` for the server's superuser.

PostgreSQL applies these credentials only on its first start, when the data volume is empty. Changing them later has no effect until the volume is deleted.

## Run

Start and stop all tools from the repository root:

```bash
docker compose up -d
docker compose down
```

`docker compose down -v` also deletes the data volumes. All data is lost.

## Test

The tests run in a container on the shared network. They start the tools first if they are not running:

```bash
docker compose -f tests/docker-compose.yml run --rm postgres-tests
```
