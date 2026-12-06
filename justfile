# Análisis estático y tests, antes de commitear
check:
    flutter analyze --no-fatal-infos
    flutter test

# APK release instalada en el celular conectado (USB o depuración inalámbrica), sin borrar sus datos
release-phone:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! grep -Eq '^SUPABASE_URL=https://[a-z0-9]+\.supabase\.co' .env || ! grep -Eq '^SUPABASE_ANON_KEY=.+' .env; then
        echo "El .env no tiene las credenciales reales de Supabase: la APK saldría sin sincronización." >&2
        exit 1
    fi
    phone=$(adb devices | awk 'NR > 1 && $2 == "device" && $1 !~ /^emulator-/ && !found { print $1; found = 1 }')
    if [[ -z "$phone" ]]; then
        echo "No hay ningún celular conectado: activá la depuración inalámbrica o conectalo por USB." >&2
        exit 1
    fi
    flutter build apk --release
    # install -r actualiza conservando los datos; flutter install desinstala antes y los borraría.
    adb -s "$phone" install -r build/app/outputs/flutter-apk/app-release.apk

# El workflow Release compila Android y Windows y la app ofrece la versión al abrirse.
# Las notas las lee el usuario: en lenguaje no técnico, una línea por cambio.
# Publica una versión: sube el build del pubspec, crea el tag con las notas y lo pushea
[positional-arguments]
release version notes:
    #!/usr/bin/env bash
    set -euo pipefail
    version="$1"
    notes="$2"
    if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "La versión va como 1.2.0." >&2
        exit 1
    fi
    if [[ -n "$(git status --porcelain)" ]]; then
        echo "Hay cambios sin commitear." >&2
        exit 1
    fi
    if [[ "$(git branch --show-current)" != master ]]; then
        echo "Publicá desde master." >&2
        exit 1
    fi
    build=$(( $(sed -nE 's/^version: *[0-9.]+\+([0-9]+) *$/\1/p' pubspec.yaml) + 1 ))
    perl -pi -e "s/^version: .*/version: $version+$build/" pubspec.yaml
    git commit -qm "Versión $version" pubspec.yaml
    git tag -a "v$version" -m "$notes"
    git push origin master "v$version"
    echo "v$version (build $build) en camino: https://github.com/pablonortiz/vehicle-manager/actions"
