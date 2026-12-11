#!/bin/sh
set -eu

: "${S3_ENDPOINT:?S3_ENDPOINT manquant}"
: "${S3_BUCKET:?S3_BUCKET manquant}"
: "${EXAV_VERSION:?EXAV_VERSION manquant}"

DB_DIR="${DB_DIR:-/var/lib/clamav}"
KEY="exav-v${EXAV_VERSION}.exavdb"
OUT="/tmp/${KEY}"

aws configure set default.s3.addressing_style path

state() {
  cat "$DB_DIR"/*.cvd "$DB_DIR"/*.cld 2>/dev/null | sha256sum | cut -d' ' -f1
}

published() {
  aws --endpoint-url "$S3_ENDPOINT" s3api head-object \
    --bucket "$S3_BUCKET" --key "$KEY" >/dev/null 2>&1
}

if ! aws --endpoint-url "$S3_ENDPOINT" s3api head-bucket --bucket "$S3_BUCKET" >/dev/null 2>&1; then
  echo "==> Création du bucket ${S3_BUCKET}"
  aws --endpoint-url "$S3_ENDPOINT" s3 mb "s3://${S3_BUCKET}"
fi

echo "==> freshclam"
before=$(state)
rc=0
freshclam --datadir="$DB_DIR" --stdout || rc=$?
if [ "$rc" -gt 1 ]; then
  echo "freshclam a échoué (code $rc)" >&2
  exit "$rc"
fi
after=$(state)

if [ "$before" = "$after" ] && published; then
  echo "==> Signatures inchangées et ${KEY} déjà publié : rien à faire."
  exit 0
fi

echo "==> Compilation de ${KEY} (exav $(exav --version 2>/dev/null || echo "$EXAV_VERSION"))"
exav -d "$DB_DIR" --build-db "$OUT"
ls -lh "$OUT"

echo "==> Publication sur s3://${S3_BUCKET}/${KEY}"
aws --endpoint-url "$S3_ENDPOINT" s3 cp "$OUT" "s3://${S3_BUCKET}/${KEY}"
rm -f "$OUT"

echo "==> OK : ${S3_ENDPOINT}/${S3_BUCKET}/${KEY}"
