#!/usr/bin/env bash
# Run from a disposable directory containing the compiled httpsLoopback fixture.
set -euo pipefail
unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
export NO_PROXY='*' no_proxy='*'
for name in root other; do
    openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=$name" \
        -addext basicConstraints=critical,CA:TRUE -keyout "$name.key" -out "$name.pem" 2>/dev/null
done
echo invalid >invalid.pem
openssl req -new -newkey rsa:2048 -nodes -subj /CN=localhost -keyout key.pem -out server.csr 2>/dev/null
printf 'subjectAltName=DNS:localhost\nextendedKeyUsage=serverAuth\n' >extensions
for days in 1 -1; do
    openssl x509 -req -in server.csr -CA root.pem -CAkey root.key -CAcreateserial \
        -extfile extensions -days "$days" -out "server$days.pem"
done
openssl x509 -req -in server.csr -CA other.pem -CAkey other.key -CAcreateserial \
    -extfile extensions -days 1 -out serverOther.pem
node - <<'JS' &
const fs = require("node:fs");
const https = require("node:https");
let ready = 0;
function markReady() {
    if (++ready === 5) fs.writeFileSync("ready", "");
}
function listen(port, days, options) {
    const key = fs.readFileSync("key.pem");
    const cert = fs.readFileSync(`server${days}.pem`);
    https.createServer({key, cert, ...options}, (request, response) => {
        response.writeHead(request.url === "/" ? 200 : 404);
        response.end(request.url === "/" ? "moi" : "missing");
    }).listen(port, "127.0.0.1", markReady);
}
listen(19443, 1, {minVersion: "TLSv1.2", maxVersion: "TLSv1.2"});
listen(19447, "Other", {minVersion: "TLSv1.3"});
require("node:net").createServer(socket => socket.on("error", () => {}))
    .listen(19448, "127.0.0.1", markReady);
listen(19444, -1, {});
listen(19445, 1, {minVersion: "TLSv1", maxVersion: "TLSv1.1", ciphers: "DEFAULT@SECLEVEL=0"});
JS
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for i in {1..100}; do [[ -f ready ]] && break; sleep .05; done
test -f ready
status=0
# Supply the second server CA as the default even on minimal images.
CURL_CA_BUNDLE="$PWD/other.pem" MOIS_MEMORY_REPORT=1 timeout 50 ./httpsLoopback 2>https-report || status=$?
cat https-report >&2
if [[ $status != 42 ]]; then echo "httpsLoopback returned $status" >&2; exit 1; fi
grep -Fq 'live blocks 0, live bytes 0' https-report
