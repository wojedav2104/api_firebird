#!/usr/bin/env bash
# /opt/apis/deploy.sh - despliegue seguro de la API Dart
set -euo pipefail
cd /opt/apis
echo "== 1/5 git pull =="
git pull
echo "== 2/5 dependencias =="
dart pub get
echo "== 3/5 analisis estatico =="
dart analyze
echo "== 4/5 compilar a archivo temporal =="
dart compile exe bin/server.dart -o api_server.new
mv api_server.new api_server
chmod 755 api_server
echo "== 5/5 reiniciar service =="
systemctl restart dart_api.service
systemctl --no-pager status dart_api.service
echo "== despliegue completo =="

