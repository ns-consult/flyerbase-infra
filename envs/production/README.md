# production: an example to copy

A cluster on Google Cloud that you can trust with production data. Copy this folder
into a repository of your own, or use it from a fork. The maintainers of Flyerbase don't
run it: CI tests that it plans as described here, against stand-ins for Google's API, and
nobody has applied it yet. Read your first plan with care.

## What you get

| | Here | In `envs/dev` |
|---|---|---|
| Control plane | Regional, three copies | One zone |
| Nodes | On demand, at least two in each of three zones | Spot, three in one zone |
| Deletion protection | On | Off |
| Buckets destroyed with what is in them | No | Yes |
| Postgres backups | A bucket in a second region, with old versions and a retention that can be locked | None |
| The event log's archive | In the second region, with old versions | In the cluster's region |
| Users' files | In a multi-region | In the cluster's region |
| Metrics | Managed Service for Prometheus | A Prometheus of your own |
| Logs of the pods | Cloud Logging | Cloud Logging |
| The control plane's address | Only from networks that you name | From anywhere |

## Settings

Each of these has to be set, and a plan without one, or with one that isn't safe, fails:

| Setting | What it is |
|---|---|
| `project_id` | A project of its own |
| `region`, `zones` | Where the cluster is, and three of the region's zones |
| `backup_region` | Another region, for backups and the archive |
| `files_location` | Where users' files are: a multi-region such as `US` or `EU` |
| `master_authorized_networks` | Who reaches the control plane. The whole internet is refused |
| `state_bucket`, `state_kms_key` | From [`bootstrap`](../../bootstrap/README.md), which you run once in this project |

Set `postgres_service_accounts` too: `{namespace}/{release}-pg` for each environment that
backs its database up. The rest is in [variables.tf](variables.tf).

```sh
cp envs/production/production.tfvars.example envs/production/production.tfvars
tofu -chdir=envs/production init -var-file=production.tfvars
tofu -chdir=envs/production plan -var-file=production.tfvars
```

## The lock on backups

For 14 days nobody can delete a backup for good, whoever they are, but somebody who may change the
bucket can take that rule away first. `lock_backups = true` closes this. **It can never be
undone**: not by you and not by Google. The bucket can't be deleted before its last object
is old enough, and Google keeps the project from being deleted. So turn it on once a backup
and a [restore](https://github.com/ns-consult/flyerbase/blob/main/docs/operations.md#restore-postgres-from-a-backup)
have worked.

Why these numbers: Flyerbase promises that an erased person is gone from everywhere after
[30 days](https://github.com/ns-consult/flyerbase/blob/main/docs/erasure.md). Barman deletes
a backup after 21 days, and its old version goes 7 days later. Google's own soft delete is off,
since it would add 7 more. Leave the chart's `postgres.backup.retentionDays` (21) and
`softDeleteDays` (7, here the days of an old version) as they are. The archive has no retention, because
an erasure has to take people out of it.

## What it costs while idle

About **$700 a month** in `us-central1`, before traffic, load balancers, stored data and
metrics. List prices of December 2026, so check them for your region:

| | A month |
|---|---|
| 6 `e2-standard-4` nodes, on demand, at $0.134 an hour | $587 |
| The regional control plane at $0.10 an hour. The free tier is for zonal ones | $73 |
| 6 disks of 50 GB | about $30 |
| Cloud NAT | a few dollars |

Google bills managed metrics by the sample: $0.06 for a million. A cluster that sends 1,000 a
second comes to about $160 a month. Commitments for one or three years make the nodes
cheaper. `nodes_per_zone = 1` halves them, but then one node's upgrade takes a whole zone's copies away.

## What is still yours to do

- **Install the platform.** `platform_repo_url` is a repository of your own with Argo CD
  applications. Don't point it at `deploy/argocd` of the flyerbase repository: that is what the
  maintainers' cluster runs, with their demo and website.
- **Spread it over the zones.** The nodes alone don't do it. Follow
  [A lost zone](https://github.com/ns-consult/flyerbase/blob/main/docs/operations.md#a-lost-zone).
- **Turn on backups and the archive** in the environment's values (`postgres.backup`, `archive`), with the
  names from `tofu output buckets`. The archive and the files are reached with an
  [HMAC key](https://github.com/ns-consult/flyerbase/blob/main/docs/storage.md) of a service account
  that you make. This example gives access to the backups only.
- **Alerts.** Managed Prometheus collects GKE's metrics. Flyerbase's own metrics and
  alerts need `deploy/observability/prometheus` of the flyerbase repository, or
  `PodMonitoring` resources and rules that you write.
- **Secrets outside the region**, and a try at the rest of
  [A whole region lost](https://github.com/ns-consult/flyerbase/blob/main/docs/operations.md#a-whole-region-lost).
