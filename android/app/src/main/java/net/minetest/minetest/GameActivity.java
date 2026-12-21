/*
Minetest
Copyright (C) 2014-2020 MoNTE48, Maksim Gamarnik <MoNTE48@mail.ua>
Copyright (C) 2014-2020 ubulem,  Bektur Mambetov <berkut87@gmail.com>

This program is free software; you can redistribute it and/or modify
it under the terms of the GNU Lesser General Public License as published by
the Free Software Foundation; either version 2.1 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU Lesser General Public License for more details.

You should have received a copy of the GNU Lesser General Public License along
with this program; if not, see <https://www.gnu.org/licenses/>.
*/

package net.minetest.minetest;

import org.libsdl.app.SDLActivity;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.ActivityNotFoundException;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.os.Handler;
import android.os.Looper;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.text.InputType;
import android.util.Base64;
import android.util.Log;
import android.view.KeyEvent;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.Toast;
import android.content.res.Configuration;

import androidx.annotation.Keep;
import androidx.appcompat.app.AlertDialog;
import androidx.core.content.FileProvider;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.Key;
import java.security.KeyStore;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.Locale;
import java.util.Objects;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

import org.json.JSONArray;
import org.json.JSONObject;

// Native code finds these methods by name (see porting_android.cpp).
// This annotation prevents the minifier/Proguard from mangling them.
@Keep
@SuppressWarnings("unused")
public class GameActivity extends SDLActivity {
	@Override
	protected String getMainSharedObject() {
		return getContext().getApplicationInfo().nativeLibraryDir + "/libluanti.so";
	}

	@Override
	protected String getMainFunction() {
		return "SDL_Main";
	}

	@Override
	protected String[] getLibraries() {
		return new String[] {
			"luanti"
		};
	}

	// Prevent SDL from changing orientation settings since we already set the
	// correct orientation in our AndroidManifest.xml
	@Override
	public void setOrientationBis(int w, int h, boolean resizable, String hint) {}

	enum DialogType { TEXT_INPUT, SELECTION_INPUT }
	enum DialogState { DIALOG_SHOWN, DIALOG_INPUTTED, DIALOG_CANCELED }

	private volatile DialogType lastDialogType = DialogType.TEXT_INPUT;
	private volatile DialogState inputDialogState = DialogState.DIALOG_CANCELED;
	private volatile String messageReturnValue = "";
	private int selectionReturnValue = 0;

	private native void saveSettings();

	@Override
	protected void onStop() {
		super.onStop();
		// Avoid losing setting changes in case the app is onDestroy()ed later.
		// Saving stuff in onStop() is recommended in the Android activity
		// lifecycle documentation.
		saveSettings();
	}

	private NotificationManager mNotifyManager;
	private boolean gameNotificationShown = false;

	public void showTextInputDialog(String hint, String current, int editType) {
		// Set the state before the dialog is shown so the game thread never
		// reads the state of the previous dialog.
		lastDialogType = DialogType.TEXT_INPUT;
		inputDialogState = DialogState.DIALOG_SHOWN;
		runOnUiThread(() -> showTextInputDialogUI(hint, current, editType));
	}

	public void showSelectionInputDialog(String[] optionList, int selectedIdx) {
		runOnUiThread(() -> showSelectionInputDialogUI(optionList, selectedIdx));
	}

	private void showTextInputDialogUI(String hint, String current, int editType) {
		lastDialogType = DialogType.TEXT_INPUT;
		inputDialogState = DialogState.DIALOG_SHOWN;
		final AlertDialog.Builder builder = new AlertDialog.Builder(this);
		LinearLayout container = new LinearLayout(this);
		container.setOrientation(LinearLayout.VERTICAL);
		builder.setView(container);
		AlertDialog alertDialog = builder.create();
		CustomEditText editText = new CustomEditText(this, editType);
		container.addView(editText);
		editText.setMaxLines(8);
		editText.setHint(hint);
		editText.setText(current);
		if (editType == 1)
			editText.setInputType(InputType.TYPE_CLASS_TEXT |
					InputType.TYPE_TEXT_FLAG_MULTI_LINE);
		else if (editType == 3)
			editText.setInputType(InputType.TYPE_CLASS_TEXT |
					InputType.TYPE_TEXT_VARIATION_PASSWORD);
		else
			editText.setInputType(InputType.TYPE_CLASS_TEXT);
		editText.setSelection(Objects.requireNonNull(editText.getText()).length());
		final InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
		editText.setOnKeyListener((view, keyCode, event) -> {
			// For multi-line, do not submit the text after pressing Enter key
			if (keyCode == KeyEvent.KEYCODE_ENTER && editType != 1) {
				imm.hideSoftInputFromWindow(editText.getWindowToken(), 0);
				inputDialogState = DialogState.DIALOG_INPUTTED;
				messageReturnValue = editText.getText().toString();
				alertDialog.dismiss();
				return true;
			}
			return false;
		});
		// For multi-line, add Done button since Enter key does not submit text
		if (editType == 1) {
			Button doneButton = new Button(this);
			container.addView(doneButton);
			doneButton.setText(R.string.ime_dialog_done);
			doneButton.setOnClickListener((view -> {
				imm.hideSoftInputFromWindow(editText.getWindowToken(), 0);
				inputDialogState = DialogState.DIALOG_INPUTTED;
				messageReturnValue = editText.getText().toString();
				alertDialog.dismiss();
			}));
		}
		alertDialog.setOnCancelListener(dialog -> {
			getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN);
			inputDialogState = DialogState.DIALOG_CANCELED;
			messageReturnValue = current;
		});
		alertDialog.show();
		editText.requestFocusTryShow();
	}

	public void showSelectionInputDialogUI(String[] optionList, int selectedIdx) {
		lastDialogType = DialogType.SELECTION_INPUT;
		inputDialogState = DialogState.DIALOG_SHOWN;
		final AlertDialog.Builder builder = new AlertDialog.Builder(this);
		builder.setSingleChoiceItems(optionList, selectedIdx, (dialog, selection) -> {
			inputDialogState = DialogState.DIALOG_INPUTTED;
			selectionReturnValue = selection;
			dialog.dismiss();
		});
		builder.setOnCancelListener(dialog -> {
			inputDialogState = DialogState.DIALOG_CANCELED;
			selectionReturnValue = selectedIdx;
		});
		AlertDialog alertDialog = builder.create();
		alertDialog.show();
	}

	public int getLastDialogType() {
		return lastDialogType.ordinal();
	}

	public int getInputDialogState() {
		return inputDialogState.ordinal();
	}

	public String getDialogMessage() {
		inputDialogState = DialogState.DIALOG_CANCELED;
		return messageReturnValue;
	}

	public int getDialogSelection() {
		inputDialogState = DialogState.DIALOG_CANCELED;
		return selectionReturnValue;
	}

	public float getDensity() {
		return getResources().getDisplayMetrics().density;
	}

	public int getDisplayHeight() {
		return getResources().getDisplayMetrics().heightPixels;
	}

	public int getDisplayWidth() {
		return getResources().getDisplayMetrics().widthPixels;
	}

	public void openURI(String uri) {
		Intent browserIntent = new Intent(Intent.ACTION_VIEW, Uri.parse(uri));
		try {
			startActivity(browserIntent);
		} catch (ActivityNotFoundException e) {
			runOnUiThread(() -> Toast.makeText(this, R.string.no_web_browser, Toast.LENGTH_SHORT).show());
		}
	}

	public String getUserDataPath() {
		return Utils.getUserDataDirectory(this).getAbsolutePath();
	}

	public String getCachePath() {
		return Utils.getCacheDirectory(this).getAbsolutePath();
	}

	public void shareFile(String path) {
		File file = new File(path);
		if (!file.exists()) {
			Log.e("GameActivity", "File " + file.getAbsolutePath() + " doesn't exist");
			return;
		}

		Uri fileUri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", file);

		Intent intent = new Intent(Intent.ACTION_SEND, fileUri);
		intent.setDataAndType(fileUri, getContentResolver().getType(fileUri));
		intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
		intent.putExtra(Intent.EXTRA_STREAM, fileUri);

		Intent shareIntent = Intent.createChooser(intent, null);
		startActivity(shareIntent);
	}

	public String getLanguage() {
		String langCode = Locale.getDefault().getLanguage();

		// getLanguage() still uses old language codes to preserve compatibility.
		// List of code changes in ISO 639-2:
		// https://www.loc.gov/standards/iso639-2/php/code_changes.php
		switch (langCode) {
			case "in":
				langCode = "id"; // Indonesian
				break;
			case "iw":
				langCode = "he"; // Hebrew
				break;
			case "ji":
				langCode = "yi"; // Yiddish
				break;
			case "jw":
				langCode = "jv"; // Javanese
				break;
		}

		return langCode;
	}

	// -----------------------------------------------------------------------
	// Encrypted local vault (saved server logins).
	// Values are AES-GCM encrypted with a key that never leaves the Android
	// Keystore. Strings are passed as hex to keep any UTF-8 text intact
	// through JNI. Nothing is written in clear text.
	// -----------------------------------------------------------------------
	private static final String VAULT_PREFS = "luacraft_vault";
	private static final String VAULT_KEY_ALIAS = "luacraft_vault_key";
	private static final String VAULT_KEYSTORE = "AndroidKeyStore";
	private SharedPreferences vaultPrefs;

	private SharedPreferences getVaultPrefs() {
		if (vaultPrefs == null)
			vaultPrefs = getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE);
		return vaultPrefs;
	}

	private SecretKey getOrCreateVaultKey() throws Exception {
		KeyStore ks = KeyStore.getInstance(VAULT_KEYSTORE);
		ks.load(null);
		if (ks.containsAlias(VAULT_KEY_ALIAS)) {
			Key k = ks.getKey(VAULT_KEY_ALIAS, null);
			if (k instanceof SecretKey)
				return (SecretKey) k;
			ks.deleteEntry(VAULT_KEY_ALIAS);
		}
		KeyGenerator kg = KeyGenerator.getInstance(
				KeyProperties.KEY_ALGORITHM_AES, VAULT_KEYSTORE);
		kg.init(new KeyGenParameterSpec.Builder(VAULT_KEY_ALIAS,
				KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
				.setBlockModes(KeyProperties.BLOCK_MODE_GCM)
				.setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
				.setKeySize(256)
				.build());
		return kg.generateKey();
	}

	private static byte[] hexToBytes(String s) {
		if (s == null)
			return new byte[0];
		int n = s.length() / 2;
		byte[] out = new byte[n];
		for (int i = 0; i < n; i++) {
			int hi = Character.digit(s.charAt(i * 2), 16);
			int lo = Character.digit(s.charAt(i * 2 + 1), 16);
			if (hi < 0 || lo < 0)
				throw new IllegalArgumentException("bad hex");
			out[i] = (byte) ((hi << 4) | lo);
		}
		return out;
	}

	private static String bytesToHex(byte[] b) {
		char[] digits = "0123456789abcdef".toCharArray();
		char[] out = new char[b.length * 2];
		for (int i = 0; i < b.length; i++) {
			int v = b[i] & 0xff;
			out[i * 2] = digits[v >>> 4];
			out[i * 2 + 1] = digits[v & 15];
		}
		return new String(out);
	}

	public synchronized boolean vaultSet(String nameHex, String valueHex) {
		if (Build.VERSION.SDK_INT < 23)
			return false;
		try {
			byte[] value = hexToBytes(valueHex);
			SecretKey key = getOrCreateVaultKey();
			byte[] iv = new byte[12];
			new SecureRandom().nextBytes(iv);
			Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
			cipher.init(Cipher.ENCRYPT_MODE, key, new GCMParameterSpec(128, iv));
			byte[] ct = cipher.doFinal(value);
			byte[] combined = new byte[iv.length + ct.length];
			System.arraycopy(iv, 0, combined, 0, iv.length);
			System.arraycopy(ct, 0, combined, iv.length, ct.length);
			String stored = Base64.encodeToString(combined, Base64.NO_WRAP);
			return getVaultPrefs().edit().putString(nameHex, stored).commit();
		} catch (Exception e) {
			Log.e("GameActivity", "vaultSet failed", e);
			return false;
		}
	}

	public synchronized String vaultGet(String nameHex) {
		if (Build.VERSION.SDK_INT < 23)
			return null;
		try {
			String stored = getVaultPrefs().getString(nameHex, null);
			if (stored == null)
				return null;
			byte[] combined = Base64.decode(stored, Base64.NO_WRAP);
			if (combined.length < 28)
				return null;
			byte[] iv = Arrays.copyOfRange(combined, 0, 12);
			byte[] ct = Arrays.copyOfRange(combined, 12, combined.length);
			SecretKey key = getOrCreateVaultKey();
			Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
			cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, iv));
			return bytesToHex(cipher.doFinal(ct));
		} catch (Exception e) {
			Log.e("GameActivity", "vaultGet failed", e);
			return null;
		}
	}

	public synchronized void vaultDelete(String nameHex) {
		try {
			getVaultPrefs().edit().remove(nameHex).commit();
		} catch (Exception e) {
			Log.e("GameActivity", "vaultDelete failed", e);
		}
	}

	// -----------------------------------------------------------------------
	// LuaCraft in-app updater.
	// Checks a JSON manifest or a GitHub release, downloads the APK in the
	// app's external files directory and opens the Android installer.
	// -----------------------------------------------------------------------
	private static final long UPDATE_MAX_BYTES = 300L * 1024L * 1024L;
	private final Object updateLock = new Object();
	private String updateState = "idle";
	private String updateVersionName = "";
	private int updateVersionCode = 0;
	private String updateUrl = "";
	private String updateNotes = "";
	private int updateProgress = 0;
	private String updateError = "";
	private boolean updateCheckRunning = false;
	private boolean updateDownloadRunning = false;

	private int parseVersionCode(String name) {
		if (name == null)
			return 0;
		String s = name.trim();
		if (s.startsWith("v") || s.startsWith("V"))
			s = s.substring(1);
		int build = 0;
		int dash = s.indexOf('-');
		if (dash >= 0) {
			String b = s.substring(dash + 1);
			s = s.substring(0, dash);
			try {
				build = Integer.parseInt(b.trim());
			} catch (NumberFormatException e) {
				build = 0;
			}
		}
		String[] parts = s.split("\\.");
		try {
			int major = parts.length > 0 ? Integer.parseInt(parts[0]) : 0;
			int minor = parts.length > 1 ? Integer.parseInt(parts[1]) : 0;
			int patch = parts.length > 2 ? Integer.parseInt(parts[2]) : 0;
			return major * 1000000 + minor * 10000 + patch * 100 + build;
		} catch (NumberFormatException e) {
			return 0;
		}
	}

	private static String readStreamText(InputStream in, int maxBytes) throws Exception {
		java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
		byte[] buf = new byte[8192];
		int n;
		while ((n = in.read(buf)) > 0) {
			if (out.size() + n > maxBytes)
				break;
			out.write(buf, 0, n);
		}
		return new String(out.toByteArray(), "UTF-8");
	}

	private static HttpURLConnection openUpdateConnection(String url)
			throws Exception {
		String current = url;
		for (int hop = 0; hop < 6; hop++) {
			HttpURLConnection conn = (HttpURLConnection) new URL(current).openConnection();
			conn.setInstanceFollowRedirects(false);
			conn.setConnectTimeout(15000);
			conn.setReadTimeout(20000);
			conn.setRequestProperty("User-Agent", "LuaCraft-Android");
			int code = conn.getResponseCode();
			if (code == 301 || code == 302 || code == 303 || code == 307 ||
					code == 308) {
				String loc = conn.getHeaderField("Location");
				conn.disconnect();
				if (loc == null || loc.isEmpty())
					throw new Exception("Redirection sans adresse");
				if (loc.startsWith("/")) {
					URL base = new URL(current);
					loc = base.getProtocol() + "://" + base.getHost() + loc;
				}
				current = loc;
				continue;
			}
			return conn;
		}
		throw new Exception("Trop de redirections");
	}

	public void updateCheck(String url) {
		final String checkUrl = (url == null) ? "" : url.trim();
		if (checkUrl.isEmpty()) {
			return;
		}
		synchronized (updateLock) {
			if (updateCheckRunning || updateDownloadRunning)
				return;
			updateCheckRunning = true;
			updateState = "checking";
			updateError = "";
			updateVersionName = "";
			updateVersionCode = 0;
			updateUrl = "";
			updateNotes = "";
			updateProgress = 0;
		}
		Thread t = new Thread(() -> {
			String state = "error";
			String err = "";
			String vname = "";
			int vcode = 0;
			String apkUrl = "";
			String notes = "";
			try {
				HttpURLConnection conn = openUpdateConnection(checkUrl);
				int code = conn.getResponseCode();
				if (code != 200) {
					conn.disconnect();
					err = "Erreur HTTP " + code;
				} else {
					InputStream in = conn.getInputStream();
					String body = readStreamText(in, 512 * 1024);
					in.close();
					conn.disconnect();
					JSONObject obj = new JSONObject(body);
					if (obj.has("version_code") || obj.has("versionCode")) {
						vcode = obj.optInt("version_code",
								obj.optInt("versionCode", 0));
						vname = obj.optString("version_name",
								obj.optString("versionName", ""));
						apkUrl = obj.optString("url",
								obj.optString("apk_url", ""));
						notes = obj.optString("notes",
								obj.optString("description",
									obj.optString("body", "")));
						if (vcode <= 0 && !vname.isEmpty())
							vcode = parseVersionCode(vname);
						if (apkUrl.isEmpty()) {
							state = "error";
							err = "Adresse de l'APK absente";
						} else if (vcode > BuildConfig.VERSION_CODE) {
							state = "available";
						} else {
							state = "uptodate";
						}
					} else if (obj.has("tag_name") || obj.has("assets")) {
						String tag = obj.optString("tag_name", "");
						vname = tag;
						if (vname.startsWith("v") || vname.startsWith("V"))
							vname = vname.substring(1);
						vcode = parseVersionCode(tag);
						// Plain tags such as "V0" have no numeric version: compare the
						// tag with the installed version name instead.
						boolean plainTag = vcode <= 0 && !tag.isEmpty();
						if (plainTag)
							vname = tag;
						notes = obj.optString("body", "");
						JSONArray assets = obj.optJSONArray("assets");
						if (assets != null) {
							for (int i = 0; i < assets.length(); i++) {
								JSONObject a = assets.optJSONObject(i);
								if (a == null)
									continue;
								String u = a.optString("browser_download_url", "");
								if (u.toLowerCase(Locale.ROOT).endsWith(".apk")) {
									apkUrl = u;
									break;
								}
							}
						}
						if (apkUrl.isEmpty()) {
							state = "uptodate";
						} else if (plainTag) {
							state = tag.equalsIgnoreCase(BuildConfig.VERSION_NAME)
									? "uptodate" : "available";
						} else if (vcode > BuildConfig.VERSION_CODE) {
							state = "available";
						} else {
							state = "uptodate";
						}
					} else {
						err = "Format de mise à jour inconnu";
					}
				}
			} catch (Exception e) {
				Log.e("GameActivity", "updateCheck failed", e);
				err = "Impossible de vérifier la mise à jour";
			}
			synchronized (updateLock) {
				updateState = state;
				updateError = err;
				updateVersionName = vname;
				updateVersionCode = vcode;
				updateUrl = apkUrl;
				updateNotes = notes;
				updateProgress = 0;
				updateCheckRunning = false;
			}
		}, "LuaCraftUpdateCheck");
		t.setDaemon(true);
		t.start();
	}

	public String updateStatus() {
		synchronized (updateLock) {
			try {
				JSONObject o = new JSONObject();
				o.put("state", updateState);
				o.put("version_name", updateVersionName);
				o.put("version_code", updateVersionCode);
				o.put("url", updateUrl);
				o.put("notes", updateNotes);
				o.put("progress", updateProgress);
				o.put("error", updateError);
				return o.toString();
			} catch (Exception e) {
				return "{\"state\":\"error\",\"error\":\"json\"}";
			}
		}
	}

	private File getUpdateFile() {
		File dir = getExternalFilesDir(null);
		if (dir == null)
			return null;
		return new File(new File(dir, "updates"), "LuaCraft-update.apk");
	}

	public void updateDownload() {
		final String url;
		synchronized (updateLock) {
			if (updateDownloadRunning || updateCheckRunning)
				return;
			if (updateUrl == null || updateUrl.isEmpty()) {
				updateState = "error";
				updateError = "Aucune mise à jour à télécharger";
				return;
			}
			updateDownloadRunning = true;
			updateState = "downloading";
			updateProgress = 0;
			updateError = "";
			url = updateUrl;
		}
		Thread t = new Thread(() -> {
			String state = "error";
			String err = "";
			File tmp = null;
			try {
				File target = getUpdateFile();
				if (target == null)
					throw new Exception("Stockage indisponible");
				File dir = target.getParentFile();
				if (dir != null && !dir.exists() && !dir.mkdirs())
					throw new Exception("Dossier de mise à jour impossible à créer");
				tmp = new File(dir, "LuaCraft-update.apk.part");
				if (tmp.exists())
					tmp.delete();
				HttpURLConnection conn = openUpdateConnection(url);
				int code = conn.getResponseCode();
				if (code != 200) {
					conn.disconnect();
					throw new Exception("Erreur HTTP " + code);
				}
				long total = (long) conn.getContentLength();
				if (total > UPDATE_MAX_BYTES) {
					conn.disconnect();
					throw new Exception("Fichier trop volumineux");
				}
				InputStream in = conn.getInputStream();
				FileOutputStream out = new FileOutputStream(tmp);
				byte[] buf = new byte[16 * 1024];
				long done = 0;
				int lastProgress = -1;
				int n;
				while ((n = in.read(buf)) > 0) {
					done += n;
					if (done > UPDATE_MAX_BYTES) {
						throw new Exception("Fichier trop volumineux");
					}
					out.write(buf, 0, n);
					if (total > 0) {
						int p = (int) Math.min(100L, done * 100L / total);
						if (p != lastProgress) {
							lastProgress = p;
							synchronized (updateLock) {
								updateProgress = p;
							}
						}
					}
				}
				out.flush();
				out.close();
				in.close();
				conn.disconnect();
				if (done <= 0)
					throw new Exception("Téléchargement vide");
				if (target.exists())
					target.delete();
				if (!tmp.renameTo(target))
					throw new Exception("Écriture du fichier impossible");
				tmp = null;
				state = "ready";
				synchronized (updateLock) {
					updateProgress = 100;
				}
			} catch (Exception e) {
				Log.e("GameActivity", "updateDownload failed", e);
				err = e.getMessage();
				if (err == null || err.isEmpty())
					err = "Téléchargement échoué";
				else if (err.length() > 120)
					err = err.substring(0, 120);
				if (tmp != null && tmp.exists())
					tmp.delete();
			}
			synchronized (updateLock) {
				updateState = state;
				updateError = err;
				updateDownloadRunning = false;
			}
		}, "LuaCraftUpdateDownload");
		t.setDaemon(true);
		t.start();
	}

	public void updateInstall() {
		final File file = getUpdateFile();
		final String state;
		synchronized (updateLock) {
			state = updateState;
		}
		if (!("ready".equals(state) || "permission".equals(state)) ||
				file == null || !file.exists()) {
			synchronized (updateLock) {
				updateState = "error";
				updateError = "Fichier de mise à jour introuvable";
			}
			return;
		}
		runOnUiThread(() -> {
			try {
				if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
						!getPackageManager().canRequestPackageInstalls()) {
					synchronized (updateLock) {
						updateState = "permission";
						updateError = "Autorisez les installations depuis cette application puis appuyez encore sur Installer";
					}
					Intent settingsIntent = new Intent(
							Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
							Uri.parse("package:" + getPackageName()));
					settingsIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
					startActivity(settingsIntent);
					return;
				}
				Uri apkUri = FileProvider.getUriForFile(this,
						getPackageName() + ".fileprovider", file);
				Intent installIntent = new Intent(Intent.ACTION_VIEW);
				installIntent.setDataAndType(apkUri,
						"application/vnd.android.package-archive");
				installIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION |
						Intent.FLAG_ACTIVITY_NEW_TASK);
				startActivity(installIntent);
				synchronized (updateLock) {
					updateState = "ready";
					updateError = "";
				}
			} catch (Exception e) {
				Log.e("GameActivity", "updateInstall failed", e);
				synchronized (updateLock) {
					updateState = "error";
					updateError = "Impossible d'ouvrir l'installeur";
				}
			}
		});
	}

	public boolean hasPhysicalKeyboard() {
		return getContext().getResources().getConfiguration().keyboard != Configuration.KEYBOARD_NOKEYS;
	}

	// TODO: share code with UnzipService.createNotification
	private void updateGameNotification() {
		if (mNotifyManager == null) {
			mNotifyManager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
		}

		if (!gameNotificationShown) {
			mNotifyManager.cancel(MainActivity.NOTIFICATION_ID_GAME);
			return;
		}

		Notification.Builder builder;
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			builder = new Notification.Builder(this, MainActivity.NOTIFICATION_CHANNEL_ID);
		} else {
			builder = new Notification.Builder(this);
		}

		Intent notificationIntent = new Intent(this, GameActivity.class);
		notificationIntent.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
			| Intent.FLAG_ACTIVITY_SINGLE_TOP);
		int pendingIntentFlag = 0;
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
			pendingIntentFlag = PendingIntent.FLAG_MUTABLE;
		}
		PendingIntent intent = PendingIntent.getActivity(this, 0,
			notificationIntent, pendingIntentFlag);

		builder.setContentTitle(getString(R.string.game_notification_title))
			.setSmallIcon(R.mipmap.ic_launcher)
			.setContentIntent(intent)
			.setOngoing(true);

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			// This avoids a stuck notification if the app is killed while
			// in-game: (1) if the user closes the app from the "Recents" screen
			// or (2) if the system kills the app while it is in background.
			// onStop is called too early to remove the notification and
			// onDestroy is often not called at all, so there's this hack instead.
			builder.setTimeoutAfter(16000);

			// Replace the notification just before it expires as long as the app is
			// running (and we're still in-game).
			final Handler handler = new Handler(Looper.getMainLooper());
			handler.postDelayed(new Runnable() {
				@Override
				public void run() {
					if (gameNotificationShown) {
						updateGameNotification();
					}
				}
			}, 15000);
		}

		mNotifyManager.notify(MainActivity.NOTIFICATION_ID_GAME, builder.build());
	}


	public void setPlayingNowNotification(boolean show) {
		gameNotificationShown = show;
		updateGameNotification();
	}
}
