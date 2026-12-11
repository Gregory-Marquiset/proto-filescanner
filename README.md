podman compose up -d s3

podman compose up -d exav

curl -I http://localhost:8333/exavdb/exav-v0.0.3.exavdb

---

compose logs exav | tail -5

podman compose run --rm builder

podman compose --profile test run --rm tester
