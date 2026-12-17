package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.os.Bundle;
import android.os.FileObserver;
import java.io.*;

public class PhotoApp extends GodotApp {
    private static final int PICK = 4821;
    private FileObserver observer;
    private File output;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        output = new File(getFilesDir(), "picked-background.png");
        observer = new FileObserver(getFilesDir().getPath(), FileObserver.CLOSE_WRITE) {
            public void onEvent(int event, String name) {
                if (".exit-request".equals(name)) {
                    new File(getFilesDir(), name).delete();
                    runOnUiThread(PhotoApp.this::finishAndRemoveTask);
                } else if (".photo-request".equals(name))
                    runOnUiThread(PhotoApp.this::pick);
            }
        };
        observer.startWatching();
        signal(".photo-ready");
    }

    @Override public void onDestroy() {
        if (observer != null) observer.stopWatching();
        super.onDestroy();
    }

    private void signal(String name) {
        try { new File(getFilesDir(), name).createNewFile(); }
        catch (IOException ignored) {}
    }

    private void pick() {
        new File(getFilesDir(), ".photo-request").delete();
        Intent photo = new Intent("android.provider.action.PICK_IMAGES").setType("image/*");
        if (android.os.Build.VERSION.SDK_INT < 33 && photo.resolveActivity(getPackageManager()) == null)
            photo = new Intent("android.intent.action.OPEN_DOCUMENT").setType("image/*")
                .addCategory(Intent.CATEGORY_OPENABLE);
        try { startActivityForResult(photo, PICK); }
        catch (RuntimeException e) { signal(output.getName() + ".error"); }
    }

    @Override public void onActivityResult(int code, int result, Intent data) {
        if (code != PICK) {
            super.onActivityResult(code, result, data);
            return;
        }
        if (result != Activity.RESULT_OK || data == null || data.getData() == null) {
            signal(output.getName() + ".cancel");
            return;
        }
        Uri image = data.getData();
        new Thread(() -> decode(image)).start();
    }

    private void decode(Uri image) {
        File temp = new File(getFilesDir(), "photo.part");
        try {
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inJustDecodeBounds = true;
            try (InputStream in = getContentResolver().openInputStream(image)) {
                BitmapFactory.decodeStream(in, null, options);
            }
            options.inJustDecodeBounds = false;
            options.inSampleSize = 1;
            while (Math.max(options.outWidth, options.outHeight) / options.inSampleSize > 2560)
                options.inSampleSize *= 2;
            try (InputStream in = getContentResolver().openInputStream(image);
                 OutputStream out = new FileOutputStream(temp)) {
                Bitmap photo = BitmapFactory.decodeStream(in, null, options);
                if (photo == null || !photo.compress(Bitmap.CompressFormat.PNG, 100, out))
                    throw new IOException();
                photo.recycle();
            }
            if (!temp.renameTo(output)) throw new IOException();
        } catch (Exception e) {
            temp.delete();
            signal(output.getName() + ".error");
        }
    }
}
