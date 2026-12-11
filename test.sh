#!/bin/sh
set -u
printf 'TCPSocket 3310\nTCPAddr exav\n' > /tmp/clamd.conf

echo "==> PING"
clamdscan --config-file=/tmp/clamd.conf --ping 30 || { echo "exav ne répond pas"; exit 1; }

echo "==> Fichier sain"
echo "bonjour" > /tmp/clean.txt
clamdscan --config-file=/tmp/clamd.conf --stream --no-summary /tmp/clean.txt

echo "==> EICAR (faux virus de test, inoffensif)"
printf '%s' 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*' > /tmp/eicar.txt
if clamdscan --config-file=/tmp/clamd.conf --stream --no-summary /tmp/eicar.txt; then
  echo "ÉCHEC : EICAR non détecté"; exit 1
else
  echo "OK : EICAR détecté"
fi
