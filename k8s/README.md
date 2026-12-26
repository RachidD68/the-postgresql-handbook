# k8s/ — Lumina on Kubernetes (Appendix G)

A local lab for Appendix G: the Lumina database as a three-instance
[CloudNativePG](https://cloudnative-pg.io) cluster on [kind](https://kind.sigs.k8s.io),
with WAL archiving and backups to an S3-compatible store, a switchover, a
failover, and a restore. Nothing here is needed for Chapters 1–23; the compose
file at the repository root remains the book's environment.

Everything below was run end to end on kind 0.33.0 and kubectl 1.36.1 (Docker
Desktop on Windows 11). Run the commands from the repository root. They act on
your **current kubectl context**; `kind create cluster` switches it to the new
cluster, and deleting the cluster does not switch it back.

## What is in the folder

| File | What it is |
|---|---|
| `kind-config.yaml` | One control plane and three workers, node image pinned by digest |
| `install-operators.ps1` | Downloads, checksums and applies the three operator manifests |
| `object-store.yaml` | Namespace `lumina`, the S3 credentials, and a one-pod RustFS object store |
| `lumina-cluster.yaml` | The `ImageCatalog`, the `ObjectStore`, and the three-instance `Cluster` |
| `backup.yaml` | One on-demand `Backup` and a nightly `ScheduledBackup` |
| `restore.yaml` | A second `Cluster` bootstrapped from the backup and the archived WAL |

## Pinned versions

| Component | Version | Pin |
|---|---|---|
| kind node image | `kindest/node:v1.37.0` | `sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5` |
| CloudNativePG manifest | 1.30.2 | file `sha256:ea4cc355b394e10661d30c6b409cefb19029dd973bccb76b1ed8c789985bc68c` |
| cert-manager manifest | 1.21.3 | file `sha256:c04a51295adda2b1a775146751f973e787190778c7f35180861d9678876e5c74` |
| Barman Cloud plugin manifest | 0.16.0 | file `sha256:aee614683892dd4b44ff9f7afaca55254f1c28de17abbaa0552bf2e1228f7155` |
| PostgreSQL | `pgvector/pgvector:0.8.7-pg19` | `sha256:89879f41d564f67b0c1462a491d16fcbc6de39ac10db17e7a4bba2138a5e0ba5` |
| Object store | `rustfs/rustfs:1.0.6` | `sha256:ee717072290bec9b11abfc0365f8310b00df1cd9b3639943edae47bdef05044a` |
| `kubectl cnpg` plugin (Windows x86_64) | 1.30.2 | archive `sha256:3cd6dae07bc9176a1808b86e8e7f06df438d030c4288fc85e352fc67c355612e` |

The lab was run on CloudNativePG 1.30.2 and stays pinned to it. The project
supports the 1.30 line until 2027-03-10 and lists Kubernetes 1.37, the node
version here, as tested but not supported on it. CloudNativePG 1.31.0
(2026-12-10) supports Kubernetes 1.37; this lab has not been run on it. Its
release notes list what differs for a lab like this one: a new cluster's
`smartShutdownTimeout` defaults to 0 (180 seconds in 1.30), a database the
operator creates no longer grants `CONNECT` to `PUBLIC`, instances are
bootstrapped by an init container and not a separate `Job`, and upgrading the
operator restarts every cluster once. To try 1.31, change the version and the
SHA-256 in `install-operators.ps1` together.

The two images this folder's own manifests name are pinned by tag and digest.
The three upstream manifests name their images by tag only, so the pin is the
checksum of the manifest file, which `install-operators.ps1` verifies before it
applies anything. For the record, those tags resolved to these digests on
2026-11-22:

| Image | Digest |
|---|---|
| `ghcr.io/cloudnative-pg/cloudnative-pg:1.30.2` | `sha256:f96f6be3d81ec93819b443c665c575c609342fca840df90d4d87dae314a5b913` |
| `ghcr.io/cloudnative-pg/plugin-barman-cloud:v0.16.0` | `sha256:6404a416718bd7aad943c67a25a7bb20d0558b43edfeab0bf167f013ca435882` |
| `ghcr.io/cloudnative-pg/plugin-barman-cloud-sidecar:v0.16.0` | `sha256:c669259e20ed1e11fad821f735c396c19d929985aa05b9544b13ecc8b5a386d0` |
| `quay.io/jetstack/cert-manager-controller:v1.21.3` | `sha256:9f4f96a33c7774cef24466fcd85031997531a03a8d117f151126baa8d1290dcc` |
| `quay.io/jetstack/cert-manager-webhook:v1.21.3` | `sha256:055ac8e9de6a0ba6763794838fe38944acc650f68ebe1b01dd8be079e580f458` |
| `quay.io/jetstack/cert-manager-cainjector:v1.21.3` | `sha256:083d0e906f8eb44e255fe4ff817ae54e49f9ed82e22f1011bb4e9e4f4b8a641f` |

The `kubectl cnpg` plugin is one executable from the
[CloudNativePG 1.30.2 release](https://github.com/cloudnative-pg/cloudnative-pg/releases/tag/v1.30.2)
(`kubectl-cnpg_1.30.2_<os>_<arch>.tar.gz`). Unpack it and put `kubectl-cnpg`
on your `PATH`. It is needed for the status report and the switchover only.

## 1. The cluster and the operators

```powershell
kind create cluster --name lumina-k8s --config k8s/kind-config.yaml
k8s/install-operators.ps1
```

The script installs CloudNativePG, then cert-manager (the Barman Cloud plugin
needs it for the certificates it talks to the operator with), then the plugin,
and waits for each deployment.

On macOS or Linux, run it with PowerShell 7 (`pwsh k8s/install-operators.ps1`);
it uses only cross-platform cmdlets. Without PowerShell, download the three
URLs at the top of the script, check each file against its pin with
`sha256sum`, and apply them in the same order with
`kubectl apply --server-side -f <file>`. The other code blocks here are
PowerShell too, but apart from the password lines in section 3 and the
`$primary` variable in section 6 they are plain `kubectl` and run unchanged in
any shell. The `kubectl cnpg` checksum in the table above is for the Windows
archive; the release page publishes checksums for the others.

## 2. The object store and the database

```powershell
kubectl apply -f k8s/object-store.yaml
kubectl apply -f k8s/lumina-cluster.yaml
kubectl wait --for=condition=Ready cluster/lumina -n lumina --timeout=600s
kubectl get pods -n lumina -L cnpg.io/instanceRole
kubectl cnpg status lumina -n lumina
```

The first instance runs `initdb`; the other two are cloned from it one after
the other, so allow four or five minutes, most of it image pulls. In the
status report, `Working WAL archiving: OK` means segments are reaching the
bucket.

Two things in `lumina-cluster.yaml` exist only because the image is not one of
CloudNativePG's own. The `ImageCatalog` states the PostgreSQL major version,
because the operator otherwise reads it from the start of the image tag and
this tag starts with pgvector's `0.8.7`. And `postgresUID` / `postgresGID` are
999, the Debian image's `postgres` user, where the operator's default is 26.

## 3. Connect

Inside the cluster, applications use three Services: `lumina-rw` (always the
primary), `lumina-ro` (standbys only) and `lumina-r` (any instance). The
operator generated the application role's password into the Secret
`lumina-app`.

```powershell
# As the superuser, on the primary's own pod:
kubectl exec -n lumina lumina-1 -c postgres -- psql -d lumina -c "SELECT version()"

# From your machine, as the application role (second terminal for the forward):
kubectl port-forward -n lumina svc/lumina-rw 5440:5432
$pw = kubectl get secret lumina-app -n lumina -o jsonpath='{.data.password}'
$env:PGPASSWORD = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($pw))
psql -h 127.0.0.1 -p 5440 -U lumina -d lumina
```

The database starts empty apart from the `vector` extension. The book's
`scripts/reset-to-chapter.ps1` is written for the compose container and is not
wired to this cluster. So that the later steps have something to prove, create
a marker table now and write its first row:

```powershell
kubectl exec -n lumina lumina-1 -c postgres -- psql -d lumina -c "CREATE TABLE drill (id integer PRIMARY KEY, note text)"
kubectl exec -n lumina lumina-1 -c postgres -- psql -d lumina -c "INSERT INTO drill VALUES (1, 'before the backup')"
```

## 4. Back up

```powershell
kubectl apply -f k8s/backup.yaml
kubectl get backup -n lumina
```

`lumina-first` reaches the `completed` phase in under a minute on a database
this small. `lumina-nightly` is the standing order: 02:00 every night.

## 5. Switch over, then fail over

```powershell
kubectl cnpg promote lumina lumina-2 -n lumina
kubectl get pods -n lumina -l cnpg.io/cluster=lumina -L cnpg.io/instanceRole
```

A switchover is planned: the operator shuts the primary down cleanly, promotes
the instance you named, and brings the old primary back as a standby. It took
about twenty seconds here. Row 1 was written on `lumina-1`; read it on the new
primary, write a second row there, and read both back on the old one:

```powershell
kubectl exec -n lumina lumina-2 -c postgres -- psql -d lumina -c "SELECT * FROM drill"
kubectl exec -n lumina lumina-2 -c postgres -- psql -d lumina -c "INSERT INTO drill VALUES (2, 'after the switchover')"
kubectl exec -n lumina lumina-1 -c postgres -- psql -d lumina -c "SELECT * FROM drill"
```

Row 2 exists in no base backup: only archived WAL can carry it into the
restore in section 6. For the unplanned version, delete the primary's pod
and watch the operator promote a standby and rebuild the pod as a replica:

```powershell
kubectl delete pod lumina-2 -n lumina
kubectl get pods -n lumina -l cnpg.io/cluster=lumina -L cnpg.io/instanceRole --watch
```

## 6. Restore

```powershell
$primary = kubectl get pods -n lumina -l cnpg.io/cluster=lumina,cnpg.io/instanceRole=primary -o name
kubectl exec -n lumina $primary -c postgres -- psql -d lumina -c "SELECT pg_switch_wal()"
kubectl apply -f k8s/restore.yaml
kubectl wait --for=condition=Ready cluster/lumina-restore -n lumina --timeout=300s
kubectl exec -n lumina lumina-restore-1 -c postgres -- psql -d lumina -c "SELECT * FROM drill"
```

The restore is a new cluster, `lumina-restore`, next to the original. It
recovers the base backup plus every archived WAL segment, so the last command
returns both rows: row 1 from the base backup and row 2 from the archive. A
fresh `initdb` would have no `drill` table at all. A segment is archived when
it fills or after five minutes (`archive_timeout`), so `pg_switch_wal()` is how
you make sure your last few changes are in the archive before a drill. It runs
only on a primary, and after section 5 that can be any of the three, hence the
first line, which asks for the pod that carries the primary label.

## Clean up

```powershell
kind delete cluster --name lumina-k8s
```

That removes the nodes, the volumes and the kubectl context. The images stay in
Docker's cache.

## What this lab is not

A kind cluster is four containers on one machine, sharing one disk. It shows
what the operator does, not how a production cluster performs or survives. The
object store here lives inside the cluster it backs up, the instances have no
CPU or memory requests, and nothing is encrypted at rest. Appendix G places the
lab beside Chapters 18 and 20; it is not a production recipe.
