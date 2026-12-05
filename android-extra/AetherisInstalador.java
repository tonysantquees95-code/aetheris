package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import androidx.core.content.FileProvider;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.File;

/** Entrega o APK baixado pelo jogo ao instalador do Android. O Android sempre pede a confirmação. */
public class AetherisInstalador extends GodotPlugin {
	public AetherisInstalador(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "AetherisInstalador";
	}

	/** Devolve "ok", "permissao" (abriu a tela para autorizar) ou "erro". */
	@UsedByGodot
	public String instalar(String caminho) {
		Activity tela = getActivity();
		if (tela == null) return "erro";
		try {
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !tela.getPackageManager().canRequestPackageInstalls()) {
				tela.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
						Uri.parse("package:" + tela.getPackageName())));
				return "permissao";
			}
			Uri arquivo = FileProvider.getUriForFile(tela, tela.getPackageName() + ".atualizacao", new File(caminho));
			Intent pedido = new Intent(Intent.ACTION_VIEW);
			pedido.setDataAndType(arquivo, "application/vnd.android.package-archive");
			pedido.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
			tela.startActivity(pedido);
			return "ok";
		} catch (Exception e) {
			Log.e("AetherisInstalador", "falha ao instalar", e);
			return "erro";
		}
	}
}
