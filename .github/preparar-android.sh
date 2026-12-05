#!/usr/bin/env bash
# Instala o modelo Android do Godot em android/build e encaixa o instalador de atualizações.
set -euo pipefail
VERSAO="${GODOT/-/.}"
MODELO="$HOME/.local/share/godot/export_templates/$VERSAO/android_source.zip"
rm -rf android && mkdir -p android/build
unzip -q "$MODELO" -d android/build
echo "$VERSAO" > android/.build_version
touch android/build/.gdignore
chmod +x android/build/gradlew
mkdir -p android/build/src/com/godot/game android/build/res/xml
cp android-extra/*.java android/build/src/com/godot/game/
cp android-extra/caminhos_atualizacao.xml android/build/res/xml/
python3 - <<'PY'
p = "android/build/AndroidManifest.xml"
s = open(p).read()
extra = """        <meta-data android:name="org.godotengine.plugin.v2.AetherisInstalador" android:value="com.godot.game.AetherisInstalador" />
        <provider android:name="com.godot.game.AetherisArquivos" android:authorities="${applicationId}.atualizacao" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/caminhos_atualizacao" />
        </provider>
"""
assert s.count("</application>") == 1
s = s.replace("</application>", extra + "    </application>")
assert s.count("<application") == 1
s = s.replace("<application", '<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />\n\n    <application')
open(p, "w").write(s)
PY
# bibliotecas comprimidas, como no APK anterior: o download da atualização fica bem menor
printf '\nandroid {\n    packagingOptions {\n        jniLibs { useLegacyPackaging = true }\n    }\n}\n' >> android/build/build.gradle
