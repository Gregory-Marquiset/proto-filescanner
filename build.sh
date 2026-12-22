#!/bin/sh
# Le builder écrit dans le volume partagé, nginx le lit en lecture seule.
#   $DATA_DIR/clamav  : signatures ClamAV (gardées d'un passage à l'autre)
#   $DATA_DIR/exavdb  : la base compilée, servie par nginx
# 1. freshclam : ne télécharge que les diffs (les signatures sont sur le volume)
# 2. rien de nouveau et base déjà publiée : on s'arrête
# 3. sinon : exav --build-db dans un fichier caché, puis renommage atomique
set -eu

: "${EXAV_VERSION:?EXAV_VERSION manquant}"

DATA_DIR="${DATA_DIR:-/srv}"
DB_DIR="$DATA_DIR/clamav"
PUBLISH_DIR="$DATA_DIR/exavdb"
KEY="exav-v${EXAV_VERSION}.exavdb"
TMP="$PUBLISH_DIR/.${KEY}.tmp"

mkdir -p "$DB_DIR" "$PUBLISH_DIR"
chown clamav:clamav "$DB_DIR"
chmod 755 "$PUBLISH_DIR"
rm -f "$TMP"   # reste d'un passage interrompu

state() {
  cat "$DB_DIR"/*.cvd "$DB_DIR"/*.cld 2>/dev/null | sha256sum | cut -d' ' -f1
}

echo "==> freshclam"
before=$(state)
rc=0
freshclam --datadir="$DB_DIR" --stdout || rc=$?
if [ "$rc" -gt 1 ]; then   # 0 = mis à jour, 1 = déjà à jour
  echo "freshclam a échoué (code $rc)" >&2
  exit "$rc"
fi
after=$(state)

if [ "$before" = "$after" ] && [ -f "$PUBLISH_DIR/$KEY" ]; then
  echo "==> Signatures inchangées et ${KEY} déjà publié : rien à faire."
  exit 0
fi

echo "==> Compilation de ${KEY} ($(exav --version 2>/dev/null || echo "exav $EXAV_VERSION"))"
exav -d "$DB_DIR" --build-db "$TMP"
chmod 644 "$TMP"

# mv sur le même disque = atomique : nginx ne sert jamais un fichier à moitié écrit
mv -f "$TMP" "$PUBLISH_DIR/$KEY"
ls -lh "$PUBLISH_DIR/$KEY"
echo "==> OK : ${KEY} publié"
