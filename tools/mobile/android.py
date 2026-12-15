"""Build optional photo-enabled Godot 4.4.1 export templates from local originals."""
import os, subprocess, tempfile, zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]
chain = root / 'build/toolchain'
os.environ.setdefault('JAVA_HOME', str(chain / 'jdk/Contents/Home'))
sdk = Path(os.environ.get('ANDROID_HOME', chain / 'sdk'))
android = Path(os.environ.get('ANDROID_JAR', sdk / 'platforms/android-35/android.jar'))
templates = chain / 'home/Library/Application Support/Godot/export_templates/4.4.1.stable'
out = root / 'build/photo-templates'
out.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory() as temp:
    tmp = Path(temp)
    # Compile against the activity interface only. The APK supplies GodotApp.
    stub = tmp / 'GodotApp.java'
    stub.write_text('package com.godot.game; public class GodotApp extends android.app.Activity {}')
    subprocess.run([Path(os.environ['JAVA_HOME'])/'bin/javac', '--release', '8', '-classpath',
                    android, '-d', tmp, stub, Path(__file__).with_name('PhotoApp.java')], check=True)
    subprocess.run([sdk/'build-tools/35.0.0/d8', '--min-api', '23', '--lib', os.environ['JAVA_HOME'], '--lib', android,
                    '--classpath', tmp, '--output', tmp, *tmp.glob('com/godot/game/PhotoApp*.class')], check=True)
    for mode in ('debug', 'release'):
        name = 'android_' + mode + '.apk'
        with zipfile.ZipFile(templates/name) as src, zipfile.ZipFile(out/name, 'w') as dst:
            for entry in src.infolist():
                data = src.read(entry)
                if entry.filename == 'AndroidManifest.xml':
                    old = 'com.godot.game.GodotApp'.encode('utf-16le')
                    assert data.count(old) == 1
                    data = data.replace(old, 'com.godot.game.PhotoApp'.encode('utf-16le'))
                dst.writestr(entry, data)
            n = 1 + sum(x.startswith('classes') and x.endswith('.dex') for x in src.namelist())
            dst.write(tmp/'classes.dex', f'classes{n}.dex')
