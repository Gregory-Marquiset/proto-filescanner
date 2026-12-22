# proto-filescanner : générer et servir notre propre base exav

```
CronJob builder ──écrit──▶ PVC ◀──lit (ro)── nginx ◀──GET/HEAD── daemon exav
       ├─ freshclam (diffs, signatures gardées sur le PVC)
       └─ exav --build-db → renommage atomique
```

- **builder** (`Dockerfile`, `build.sh`) : seul à écrire dans le volume.
  `/srv/clamav` garde les signatures (freshclam ne télécharge que les diffs),
  `/srv/exavdb` contient la base publiée.
- **exavdb** (nginx) : monte le volume en **lecture seule**, sert `/srv/exavdb`.
  Aucun droit Kubernetes, aucune écriture possible. S'il redémarre, la base reste.
- **exav** : le daemon de scan ; vérifie l'ETag toutes les 60 s et recharge à chaud.

## Environnement (Nix)

```sh
nix develop
podman build -t localhost/exav-builder:dev .
```

## Local (podman compose)

```sh
podman compose up -d exavdb
podman compose run --rm builder                   # 1er passage : téléchargement + compilation
curl -I http://localhost:8080/exav-v0.0.3.exavdb  # → 200 + ETag
podman compose up -d exav
podman compose logs -f exav                       # attendre "database installed", Ctrl+C
podman compose --profile test run --rm tester     # → OK : EICAR détecté
podman compose run --rm builder                   # 2e passage → "rien à faire"

podman compose restart exavdb
curl -I http://localhost:8080/exav-v0.0.3.exavdb  # → toujours 200

podman compose --profile test down -v             # nettoyage
```

## Kubernetes (kind)

terminal 1
```sh
kind create cluster --name exav
podman save localhost/exav-builder:dev -o builder.tar
kind load image-archive builder.tar --name exav
kubectl apply -f k8s/exavdb.yaml -f k8s/cronjob.yaml
```

terminal 2
```sh
k9s
```

| Étape | Dans k9s |
|---|---|
| Voir le PVC | `:pvc` puis `Entrée`. `exavdb-data` est `Bound` une fois nginx démarré. |
| Voir nginx | `:pods`. `exavdb-…` est `1/1`. |
| Lancer le 1er build | `:cronjobs`, sélectionne `exavdb-builder`, puis **`t`** (trigger). |
| Suivre le build | `:jobs`, `Entrée` sur le job, `Entrée` sur le pod, puis **`l`** (logs). `Esc` pour revenir. |
| Déployer exav | dans le 1er terminal : `kubectl apply -f k8s/exav.yaml` |
| Vérifier exav | `:pods`, sélectionne `exav-…`, puis **`l`** : « database installed ». |
| Redémarrer nginx | `:deploy`, sélectionne `exavdb`, puis **`r`** (rollout restart). |
| Vérifier que la base reste | `:pods`, pod `exavdb-…`, **`s`** (shell), puis `ls /srv/exavdb`. Le fichier `.exavdb` est toujours là. |

terminal 1
```sh
kubectl create configmap tester --from-file=test.sh
kubectl run tester --rm -it --restart=Never --image=docker.io/library/debian:bookworm-slim --overrides='{"spec":{"containers":[{"name":"tester","image":"docker.io/library/debian:bookworm-slim","stdin":true,"tty":true,"command":["sh","-c","apt-get update -qq && apt-get install -qq -y clamdscan >/dev/null && sh /t/test.sh"],"volumeMounts":[{"name":"t","mountPath":"/t"}]}],"volumes":[{"name":"t","configMap":{"name":"tester"}}]}}'

kind delete cluster --name exav
rm -f builder.tar
```
