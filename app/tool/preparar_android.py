"""Ajusta la carpeta android/ que genera `flutter create`:
permisos de Bluetooth, nombre de la app e icono.
Se corre solo en GitHub (ver .github/workflows/compilar.yml)."""
import pathlib
import re
import shutil

raiz = pathlib.Path(__file__).resolve().parent.parent
manifest = raiz / "android/app/src/main/AndroidManifest.xml"
m = manifest.read_text(encoding="utf-8")

permisos = """
    <uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
    <uses-feature android:name="android.hardware.bluetooth_le" android:required="true" />
"""
if "BLUETOOTH_SCAN" not in m:
    m = re.sub(r"(<manifest[^>]*>)", r"\1" + permisos, m, count=1)
m = re.sub(r'android:label="[^"]*"', 'android:label="Muñeco"', m)
manifest.write_text(m, encoding="utf-8")

# Icono
for carpeta in (raiz / "android_extra/res").iterdir():
    destino = raiz / "android/app/src/main/res" / carpeta.name
    destino.mkdir(parents=True, exist_ok=True)
    shutil.copy(carpeta / "ic_launcher.png", destino / "ic_launcher.png")

# minSdk 21 como mínimo (Bluetooth BLE)
for nombre in ("build.gradle", "build.gradle.kts"):
    g = raiz / "android/app" / nombre
    if g.exists():
        t = g.read_text(encoding="utf-8")
        t = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 21", t)
        t = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 21", t)
        g.write_text(t, encoding="utf-8")

print("Android listo: permisos, nombre e icono.")
