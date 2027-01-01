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

	// 0 = menu, 1 = nickname, 2 = server, 3 = register username, 4 = register email, 5 = login email
	var editing:Int = 0;
	var buffer:String = "";
	var nickname:String;
	var server:String;
	var regUsername:String = "";
	var regEmail:String = "";
	var loginEmail:String = "";
	var busy:Bool = false;
	var busyMessage:String = "";
	var ignoreInputFrame:Bool = false;

	override function create() {
		super.create();
		OnlineClient.init();
		OnlineAuth.load();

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

		var title = new FunkinText(0, 55, FlxG.width, Online.tr("options.title", "PSYCH ONLINE - OPTIONS"), 40);
		title.alignment = CENTER;
		add(title);

		accountText = new FunkinText(0, 120, FlxG.width, "", 22);
		accountText.alignment = CENTER;
		accountText.alpha = 0.85;
		add(accountText);

		for (i in 0...6) {
			var text = new FunkinText(0, 190 + i * 56, FlxG.width, "", 28);
			text.alignment = CENTER;
			optionTexts.push(text);
			add(text);
		}

		editText = new FunkinText(0, 290, FlxG.width, "", 30);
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
		OnlineAuth.ping(function() {
			if (FlxG.state == this && accountText != null) updateTexts();
		});
	}

	function buildMenu() {
		labels = [];
		actions = [];

		labels.push(Online.tr("options.nickname", "NICKNAME: {0}", [nickname]));
		actions.push(function() startEdit(1, nickname));

		labels.push(Online.tr("options.server", "SERVER: {0}", [server == "" ? Online.tr("options.serverOfficial", "(official list)") : server]));
		actions.push(function() startEdit(2, server));

		if (OnlineAuth.hasCredentials()) {
			labels.push(Online.tr("options.logout", "LOGOUT OF NETWORK"));
			actions.push(function() {
				OnlineAuth.logout();
				Alert.alert(Online.tr("options.loggedOutTitle", "Logged out!"), Online.tr("options.loggedOutDesc", "You have been logged out of the Psych Online Network."));
				updateTexts();
			});
		} else {
			labels.push(Online.tr("options.login", "LOGIN TO NETWORK"));
			actions.push(function() startEdit(5, ""));

			labels.push(Online.tr("options.register", "REGISTER TO NETWORK"));
			actions.push(function() startEdit(3, ""));
		}

		labels.push(Online.tr("options.back", "BACK"));
		actions.push(back);
		if (curSelected >= labels.length) curSelected = labels.length - 1;
		if (curSelected < 0) curSelected = 0;
	}

	function updateTexts() {
		if (accountText == null || editText == null || statusText == null || helpText == null || optionTexts.length == 0)
			return;
		buildMenu();
		var logged = OnlineAuth.hasCredentials() && OnlineAuth.loggedIn;
		if (logged) {
			var name = OnlineAuth.accountName != null ? OnlineAuth.accountName : Online.tr("options.accountLoggedInShort", "Logged in");
			accountText.text = Online.tr("options.accountLoggedIn", "LOGGED IN AS {0}", [name]) + (OnlineAuth.points > 0 ? Online.tr("options.accountFp", " - {0}FP", [Std.int(Math.round(OnlineAuth.points))]) : "");
		} else if (OnlineAuth.hasCredentials()) {
			accountText.text = Online.tr("options.accountUnverified", "ACCOUNT SESSION NOT VERIFIED");
		} else {
			accountText.text = Online.tr("options.accountLoggedOut", "NOT LOGGED IN TO THE PSYCH ONLINE NETWORK");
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
				case 3: editText.text = Online.tr("options.editUsername", "USERNAME: {0}_", [buffer]);
				case 4: editText.text = Online.tr("options.editEmail", "EMAIL: {0}_", [buffer]);
				case 5: editText.text = Online.tr("options.editEmail", "EMAIL: {0}_", [buffer]);
			}
			helpText.text = Online.tr("options.helpEdit", "ENTER confirm - ESC cancel");
		} else {
			helpText.text = Online.tr("options.helpMenu", "UP/DOWN select - ENTER confirm - ESC/BACK return");
		}

		if (busy) statusText.text = busyMessage;
		else if (editing == 3) statusText.text = Online.tr("options.statusUsername", "Enter a username (3-20 characters), then ENTER");
		else if (editing == 4) statusText.text = Online.tr("options.statusEmailRegister", "Enter your email for the verification code, then ENTER");
		else if (editing == 5) statusText.text = Online.tr("options.statusEmailLogin", "Enter your account email, then ENTER to receive a login code");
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

	function isValidEmail(email:String):Bool {
		var at = email.indexOf("@");
		if (at <= 0) return false;
		return email.indexOf(".", at + 1) > at + 1;
	}

	function submitEdit() {
		ignoreInputFrame = true;
		var text = buffer.trim();
		if (editing == 1) {
			var n = text;
			if (n.length < 3) n = "Player";
			if (n.length > 14) n = n.substr(0, 14);
			nickname = n;
			Options.onlineNickname = n;
			Options.save();
			editing = 0;
		} else if (editing == 2) {
			server = text;
			Options.onlineServer = server == "" ? null : server;
			Options.save();
			editing = 0;
		} else if (editing == 3) {
			if (text.length < 3) {
				Alert.alert(Online.tr("options.invalidUsername", "Invalid username"), Online.tr("options.invalidUsernameDesc", "Username must be at least 3 characters."));
				return;
			}
			regUsername = text;
			editing = 4;
			buffer = "";
		} else if (editing == 4) {
			if (!isValidEmail(text)) {
				Alert.alert(Online.tr("options.invalidEmail", "Invalid email"), Online.tr("options.invalidEmailDesc", "Please enter a valid email address."));
				return;
			}
			regEmail = text;
			editing = 0;
			sendRegister(regUsername, regEmail);
		} else if (editing == 5) {
			if (!isValidEmail(text)) {
				Alert.alert(Online.tr("options.invalidEmail", "Invalid email"), Online.tr("options.invalidEmailDesc", "Please enter a valid email address."));
				return;
			}
			loginEmail = text;
			editing = 0;
			sendLogin(loginEmail);
		}
		updateTexts();
	}

	function sendRegister(username:String, email:String, ?code:String) {
		busy = true;
		busyMessage = code == null ? Online.tr("options.statusSendingCode", "Sending verification code...") : Online.tr("options.statusVerifying", "Verifying code...");
		updateTexts();
		OnlineAuth.requestRegister(username, email, code, function(err:String, data:Dynamic) {
			busy = false;
			if (FlxG.state != this) return;
			if (err != null) {
				Alert.alert(Online.tr("options.errorRegister", "Couldn't register!"), err);
				updateTexts();
				return;
			}
			if (code == null) {
				updateTexts();
				openSubState(new OnlineVerifyCodeSubstate(Online.tr("verify.registerTitle", "Register verification"), function(entered:String) {
					sendRegister(username, email, entered);
				}));
				return;
			}
			if (!OnlineAuth.saveCredentials(data)) {
				Alert.alert(Online.tr("options.errorRegister", "Couldn't register!"), Online.tr("options.noCredentials", "The server did not return account credentials."));
				updateTexts();
				return;
			}
			OnlineAuth.ping(function() {
				if (FlxG.state == this) updateTexts();
			});
			Alert.alert(Online.tr("options.registerSuccess", "Successfully registered!"), Online.tr("options.nowLoggedIn", "You are now logged in to the Psych Online Network."));
			updateTexts();
		});
	}

	function sendLogin(email:String, ?code:String) {
		busy = true;
		busyMessage = code == null ? Online.tr("options.statusSendingLogin", "Sending login code...") : Online.tr("options.statusVerifying", "Verifying code...");
		updateTexts();
		OnlineAuth.requestLogin(email, code, function(err:String, data:Dynamic) {
			busy = false;
			if (FlxG.state != this) return;
			if (err != null) {
				Alert.alert(Online.tr("options.errorLogin", "Couldn't login!"), err);
				updateTexts();
				return;
			}
			if (code == null) {
				updateTexts();
				openSubState(new OnlineVerifyCodeSubstate(Online.tr("verify.loginTitle", "Login verification"), function(entered:String) {
					sendLogin(email, entered);
				}));
				return;
			}
			if (!OnlineAuth.saveCredentials(data)) {
				Alert.alert(Online.tr("options.errorLogin", "Couldn't login!"), Online.tr("options.noCredentials", "The server did not return account credentials."));
				updateTexts();
				return;
			}
			OnlineAuth.ping(function() {
				if (FlxG.state == this) updateTexts();
			});
			Alert.alert(Online.tr("options.loginSuccess", "Successfully logged in!"), Online.tr("options.nowLoggedIn", "You are now logged in to the Psych Online Network."));
			updateTexts();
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
			if (editing == 2 && ch == " ") return;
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
