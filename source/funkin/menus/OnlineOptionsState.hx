package funkin.menus;

#if ONLINE_ENABLED

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.MusicBeatState;
import funkin.backend.assets.Paths;
import funkin.backend.utils.CoolUtil;
import funkin.online.Alert;
import funkin.online.Online;
import funkin.online.OnlineAuth;
import funkin.online.OnlineClient;
import funkin.options.Options;
import lime.system.Clipboard;
import openfl.events.KeyboardEvent;

class OnlineOptionsState extends MusicBeatState {
	var optionTexts:Array<FunkinText> = [];
	var labels:Array<String> = [];
	var actions:Array<Void->Void> = [];
	var curSelected:Int = 0;

	var accountText:FunkinText;
	var editText:FunkinText;
	var statusText:FunkinText;
	var helpText:FunkinText;

	// 0 = menu, 1 = nickname, 2 = server, 3 = global message, 4 = register account, 5 = login token
	var editing:Int = 0;
	var buffer:String = "";
	var nickname:String;
	var server:String;
	var busy:Bool = false;
	var busyMessage:String = "";
	var ignoreInputFrame:Bool = false;

	override function create() {
		super.create();
		OnlineClient.init();

		FlxG.mouse.visible = true;
		nickname = Options.onlineNickname;
		server = Options.onlineServer ?? "";

		var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xff2b2b2b;
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);
		var lines = new FlxSprite().loadGraphic(Paths.image('coolLines'));
		lines.updateHitbox();
		lines.screenCenter();
		add(lines);

		var title = new FunkinText(0, 45, FlxG.width, Online.tr("options.title", "OPTIONS"), 40);
		title.alignment = CENTER;
		add(title);

		accountText = new FunkinText(0, 110, FlxG.width, "", 20);
		accountText.alignment = CENTER;
		accountText.alpha = 0.85;
		add(accountText);

		for (i in 0...8) {
			var text = new FunkinText(0, 155 + i * 42, FlxG.width, "", 25);
			text.alignment = CENTER;
			optionTexts.push(text);
			add(text);
		}

		editText = new FunkinText(0, 280, FlxG.width, "", 28);
		editText.alignment = CENTER;
		editText.visible = false;
		add(editText);

		statusText = new FunkinText(0, FlxG.height - 130, FlxG.width, "", 18);
		statusText.alignment = CENTER;
		statusText.alpha = 0.75;
		add(statusText);

		helpText = new FunkinText(0, FlxG.height - 60, FlxG.width, Online.tr("options.helpMenu", "UP/DOWN select - ENTER confirm - ESC/BACK return"), 16);
		helpText.alignment = CENTER;
		helpText.alpha = 0.7;
		add(helpText);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		updateTexts();

		if (OnlineClient.isCodenameServer() && OnlineAuth.hasCredentials()) {
			OnlineAuth.refresh(function(err:String, _data:Dynamic) {
				if (FlxG.state == this && err == null) updateTexts();
			});
		}
	}

	function buildMenu() {
		labels = [];
		actions = [];

		if (OnlineClient.isCodenameServer() && OnlineAuth.isLoggedIn() && OnlineAuth.accountName != null && OnlineAuth.accountName != "") {
			if (nickname != OnlineAuth.accountName) nickname = OnlineAuth.accountName;
		}

		labels.push(Online.tr("options.nickname", "NICKNAME: {0}", [nickname]));
		actions.push(function() startEdit(1, nickname));

		var typeLabel:String = OnlineClient.isPsychServer()
			? Online.tr("options.serverTypePsych", "Psych Online")
			: Online.tr("options.serverTypeCodename", "Codename Online");
		labels.push(Online.tr("options.serverType", "SERVER TYPE: {0}", [typeLabel]));
		actions.push(toggleServerType);

		var defLabel:String = OnlineClient.isCodenameServer()
			? Online.tr("options.serverDefaultCustom", "(default: {0})", [OnlineClient.DEFAULT_CODENAME_SERVERS[0]])
			: Online.tr("options.serverOfficial", "(official list)");
		labels.push(Online.tr("options.server", "SERVER: {0}", [server == "" ? defLabel : server]));
		actions.push(function() startEdit(2, server));

		if (OnlineClient.isCodenameServer()) {
			if (OnlineAuth.isLoggedIn()) {
				labels.push(Online.tr("options.logout", "LOGOUT OF ACCOUNT"));
				actions.push(logoutAccount);
			} else {
				labels.push(Online.tr("options.login", "LOGIN WITH USER TOKEN"));
				actions.push(function() startEdit(5, ""));
				labels.push(Online.tr("options.register", "REGISTER ACCOUNT"));
				actions.push(function() startEdit(4, ""));
			}
		}

		labels.push(Online.tr("options.globalMessage", "GLOBAL MESSAGE"));
		actions.push(function() startEdit(3, ""));

		labels.push(Online.tr("options.back", "BACK"));
		actions.push(back);
		if (curSelected >= labels.length) curSelected = labels.length - 1;
		if (curSelected < 0) curSelected = 0;
	}

	function toggleServerType() {
		var hadAccount:Bool = OnlineAuth.hasCredentials();
		if (hadAccount) OnlineAuth.logout();
		OnlineClient.setServerType(OnlineClient.isCodenameServer() ? OnlineClient.SERVER_TYPE_PSYCH : OnlineClient.SERVER_TYPE_CODENAME);
		if (OnlineClient.isCodenameServer()) OnlineAuth.syncNickname();
		updateTexts();
		if (hadAccount) Alert.alert(Online.tr("options.loggedOutTitle", "Logged out!"), Online.tr("options.loggedOutServer", "You have been logged out because the server was changed."));
	}

	function logoutAccount() {
		OnlineAuth.logout();
		Alert.alert(Online.tr("options.loggedOutTitle", "Logged out!"), Online.tr("options.loggedOutDesc", "You have been logged out of your account."));
		updateTexts();
	}

	function updateTexts() {
		if (accountText == null || editText == null || statusText == null || helpText == null || optionTexts.length == 0)
			return;
		buildMenu();

		if (OnlineClient.isPsychServer()) {
			accountText.text = Online.tr("options.accountDisabledPsych", "Account login is disabled on Psych Online.");
		} else if (OnlineAuth.isLoggedIn()) {
			var name = OnlineAuth.getDisplayName();
			if (name == null || name == "") name = Online.tr("options.accountLoggedInShort", "Logged in");
			accountText.text = Online.tr("options.accountLoggedIn", "LOGGED IN AS {0}", [name]);
		} else {
			accountText.text = Online.tr("options.accountLoggedOut", "NOT LOGGED IN");
		}

		for (i in 0...optionTexts.length) {
			var text = optionTexts[i];
			if (i < labels.length) {
				text.visible = editing == 0;
				text.text = (i == curSelected ? "> " : "") + labels[i] + (i == curSelected ? " <" : "");
				text.alpha = i == curSelected ? 1 : 0.8;
			} else {
				text.visible = false;
			}
		}
		accountText.visible = editing == 0;
		editText.visible = editing != 0;

		if (editing != 0) {
			switch (editing) {
				case 1: editText.text = Online.tr("options.editNickname", "NICKNAME: {0}_", [buffer]);
				case 2: editText.text = Online.tr("options.editServer", "SERVER: {0}_", [buffer]);
				case 3: editText.text = Online.tr("options.editGlobalMessage", "MESSAGE: {0}_", [buffer]);
				case 4: editText.text = Online.tr("options.editUsername", "USERNAME: {0}_", [buffer]);
				case 5: editText.text = Online.tr("options.editToken", "USER TOKEN: {0}_", [buffer]);
			}
			helpText.text = Online.tr("options.helpEdit", "ENTER confirm - ESC cancel");
		} else {
			helpText.text = Online.tr("options.helpMenu", "UP/DOWN select - ENTER confirm - ESC/BACK return");
		}

		if (busy) statusText.text = busyMessage;
		else if (editing == 4) statusText.text = Online.tr("options.statusUsername", "Enter a username (3-20 characters), then ENTER");
		else if (editing == 5) statusText.text = Online.tr("options.statusToken", "Enter your account User Token, then ENTER");
		else statusText.text = "";
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		updateTexts();
		if (ignoreInputFrame) {
			ignoreInputFrame = false;
			return;
		}
		if (editing != 0 || busy) return;
		if (controls.UP_P || FlxG.keys.justPressed.UP) changeSelection(-1);
		if (controls.DOWN_P || FlxG.keys.justPressed.DOWN) changeSelection(1);
		if (controls.BACK || FlxG.keys.justPressed.ESCAPE) {
			back();
			return;
		}
		if (controls.ACCEPT || FlxG.keys.justPressed.ENTER) {
			CoolUtil.playMenuSFX(CONFIRM);
			if (curSelected >= 0 && curSelected < actions.length && actions[curSelected] != null)
				actions[curSelected]();
		}
	}

	function back() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		FlxG.switchState(new OnlineMenuState());
	}

	function changeSelection(d:Int) {
		buildMenu();
		curSelected = FlxMath.wrap(curSelected + d, 0, labels.length - 1);
		CoolUtil.playMenuSFX(SCROLL, 0.7);
	}

	function startEdit(mode:Int, initial:String) {
		if (busy) return;
		editing = mode;
		buffer = initial == null ? "" : initial;
		updateTexts();
	}

	function submitEdit() {
		ignoreInputFrame = true;
		var text = buffer.trim();
		if (editing == 1) {
			var n = text;
			if (n.length < 3) n = "Player";
			if (n.length > 14) n = n.substr(0, 14);
			editing = 0;
			if (OnlineClient.isCodenameServer() && OnlineAuth.isLoggedIn() && n != OnlineAuth.accountName) {
				renameAccount(n);
				updateTexts();
				return;
			}
			nickname = n;
			Options.onlineNickname = n;
			Options.save();
		} else if (editing == 2) {
			var changedServer:Bool = text != server;
			var hadAccount:Bool = changedServer && OnlineAuth.hasCredentials();
			if (hadAccount) OnlineAuth.logout();
			server = text;
			Options.onlineServer = server == "" ? null : server;
			Options.save();
			editing = 0;
			if (hadAccount) Alert.alert(Online.tr("options.loggedOutTitle", "Logged out!"), Online.tr("options.loggedOutServer", "You have been logged out because the server was changed."));
		} else if (editing == 3) {
			editing = 0;
			if (text.length > 0) postGlobalMessage(text);
		} else if (editing == 4) {
			editing = 0;
			if (text.length > 0) registerAccount(text);
		} else if (editing == 5) {
			editing = 0;
			if (text.length > 0) loginAccount(text);
		}
		updateTexts();
	}

	function postGlobalMessage(message:String) {
		OnlineClient.postFrontMessage(message, function(ok:Bool, err:String) {
			if (ok) {
				Alert.alert(
					Online.tr("options.globalMessageSent", "Global message sent!"),
					Online.tr("options.globalMessageSentDesc", "Your message is now visible in the Online Menu.")
				);
			} else {
				Alert.alert(
					Online.tr("options.globalMessageError", "Couldn't send global message!"),
					err != null && err != "" ? err : Online.tr("options.globalMessageErrorDesc", "The server rejected the message or requires an account.")
				);
			}
		});
	}

	function registerAccount(username:String) {
		if (busy) return;
		busy = true;
		busyMessage = Online.tr("options.statusRegistering", "Creating account...");
		updateTexts();
		OnlineAuth.registerAccount(username, function(err:String, _data:Dynamic) {
			busy = false;
			busyMessage = "";
			if (FlxG.state == this) updateTexts();
			if (err != null) {
				Alert.alert(Online.tr("options.errorRegister", "Couldn't register!"), err);
				return;
			}
			Alert.alert(
				Online.tr("options.registerSuccess", "Successfully registered!"),
				Online.tr("options.nowLoggedIn", "You are now logged in to your account.")
			);
		});
	}

	function loginAccount(userToken:String) {
		if (busy) return;
		busy = true;
		busyMessage = Online.tr("options.statusLoggingIn", "Logging in...");
		updateTexts();
		OnlineAuth.loginWithToken(userToken, function(err:String, _data:Dynamic) {
			busy = false;
			busyMessage = "";
			if (FlxG.state == this) updateTexts();
			if (err != null) {
				Alert.alert(Online.tr("options.errorLogin", "Couldn't login!"), err);
				return;
			}
			Alert.alert(
				Online.tr("options.loginSuccess", "Successfully logged in!"),
				Online.tr("options.nowLoggedIn", "You are now logged in to your account.")
			);
		});
	}

	function renameAccount(newName:String) {
		if (busy) return;
		busy = true;
		busyMessage = Online.tr("options.statusRenaming", "Changing nickname...");
		updateTexts();
		OnlineAuth.renameAccount(newName, function(err:String, _data:Dynamic) {
			busy = false;
			busyMessage = "";
			if (FlxG.state == this) updateTexts();
			if (err != null) {
				Alert.alert(Online.tr("options.errorRename", "Couldn't change nickname!"), err);
				return;
			}
			if (FlxG.state == this) {
				nickname = Options.onlineNickname;
				updateTexts();
			}
			Alert.alert(
				Online.tr("options.nicknameChanged", "Nickname changed!"),
				Online.tr("options.nicknameChangedDesc", "Your network account name has been updated.")
			);
		});
	}

	function onKeyDown(e:KeyboardEvent) {
		if (editing == 0) return;
		var keyCode = e.keyCode;
		if (keyCode == 13) {
			submitEdit();
			return;
		}
		if (keyCode == 27) {
			ignoreInputFrame = true;
			editing = 0;
			buffer = "";
			updateTexts();
			return;
		}
		if (keyCode == 8) {
			if (buffer.length > 0) buffer = buffer.substr(0, buffer.length - 1);
			updateTexts();
			return;
		}
		if (keyCode == 86 && e.ctrlKey && Clipboard.text != null) {
			buffer += Clipboard.text;
			updateTexts();
			return;
		}
		if (e.charCode > 0) {
			var ch = String.fromCharCode(e.charCode);
			if ((editing == 2 || editing == 5) && ch == " ") return;
			buffer += ch;
			if (buffer.length > 80) buffer = buffer.substr(0, 80);
			updateTexts();
		}
	}

	override function destroy() {
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		super.destroy();
	}
}
#end
