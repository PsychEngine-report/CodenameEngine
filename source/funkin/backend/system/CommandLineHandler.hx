package funkin.backend.system;

#if sys
import sys.FileSystem;
final class CommandLineHandler {
	@:noPrivateAccess
	private static function __showHelpText():Void {
		for (s in [
			"------------------------ Codename Engine Command Line help ------------------------",
			"",
			"-help                					| Show this help",
			#if MOD_SUPPORT
			"-mod [mod name]      					| Load a specific mod",
			"-modfolder [path]    					| Sets the mod folder path",
			"-addonsfolder [path] 					| Sets the addons folder path",
			#end
			"-song [song] [difficulty] [variation]  | Go to PlayState with that song",
			"-chart [song] [difficulty] [variation] | Go to Charter with that song",
			#if ONLINE_ENABLED
			"-online               					| Open the Psych Online menu",
			"-online-host          					| Open online menu and create a room",
			"-online-room [code[;address]]          | Open online menu and join a room",
			"-online-name [name]   					| Set nickname for this session",
			"-online-server [url]  					| Set Psych Online server (ws:// or wss://)",
			"-online-song [song] [difficulty]       | Auto-select a song in the lobby (host)",
			"-online-auto-start    					| Auto ready/start after -online-song",
			#end
			"-nocolor             					| Disables colors in the terminal",
			"-nogpubitmap         					| Forces GPU only bitmaps off",
			"-nocwdfix            					| Turns off automatic working directory fix",
			#if UPDATE_CHECKING
			"-no-update-check     					| Turns off the updater"
			#end
		]) Sys.println(s);
	}

	public static function parseCommandLine(cmd:Array<String>) {
		var i:Int = 0;
		while(i < cmd.length) {
			switch(cmd[i]) {
				case null:
					break;
				case "-h" | "-help" | "help":
					__showHelpText();
					Sys.exit(0);
				#if MOD_SUPPORT
				case "-m" | "-mod" | "-currentmod":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the mod name");
						Sys.exit(1);
					} else {
						Main.modToLoad = arg.trim();
					}
				case "-modfolder":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the mod folder path");
						Sys.exit(1);
					} else if (FileSystem.exists(arg)) {
						funkin.backend.assets.ModsFolder.modsPath = arg;
					} else {
						Sys.println('[ERROR] Mod folder at "${arg}" does not exist.');
						Sys.exit(1);
					}
				case "-addonsfolder":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the addon folder path");
						Sys.exit(1);
					} else if (FileSystem.exists(arg)) {
						funkin.backend.assets.ModsFolder.addonsPath = arg;
					} else {
						Sys.println('[ERROR] Addons folder at "${arg}" does not exist.');
						Sys.exit(1);
					}
				#end
				case "-song":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the song name");
						Sys.exit(1);
					} else {
						Main.goToSong = arg;
						if ((arg = cmd[i + 1]).charAt(0) != "-") {
							i++;
							Main.goToDifficulty = arg;
							if ((arg = cmd[i + 1]).charAt(0) != "-") {
								i++;
								Main.goToVariation = arg;
							}
						}
					}
				case "-chart":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the song name");
						Sys.exit(1);
					} else {
						Main.goToSong = arg;
						Main.goToCharter = true;
						if ((arg = cmd[i + 1]).charAt(0) != "-") {
							i++;
							Main.goToDifficulty = arg;
							if ((arg = cmd[i + 1]).charAt(0) != "-") {
								i++;
								Main.goToVariation = arg;
							}
						}
					}
				#if ONLINE_ENABLED
				case "-online":
					Main.goToOnline = true;
				case "-online-host":
					Main.goToOnline = true;
					Main.onlineHost = true;
				case "-online-room":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the room code");
						Sys.exit(1);
					}
					Main.goToOnline = true;
					Main.onlineRoom = arg.trim();
				case "-online-name":
					i++;
					var arg = cmd[i];
					if (arg != null) funkin.options.Options.onlineNickname = arg.trim();
				case "-online-server":
					i++;
					var arg = cmd[i];
					if (arg != null) {
						funkin.options.Options.onlineServer = arg.trim();
						Main.onlineServerOverride = arg.trim();
					}
				case "-online-song":
					i++;
					var arg = cmd[i];
					if (arg == null) {
						Sys.println("[ERROR] You need to specify the song name");
						Sys.exit(1);
					}
					Main.goToOnline = true;
					Main.onlineSong = arg.trim();
					if (cmd[i + 1] != null && !cmd[i + 1].startsWith("-")) {
						i++;
						Main.onlineDifficulty = cmd[i].trim();
					}
				case "-online-auto-start":
					Main.onlineAutoStart = true;
				#end
				case "-nocolor":
					Main.noTerminalColor = true;
				case "-nogpubitmap":
					Main.forceGPUOnlyBitmapsOff = true;
				case "-nocwdfix":
					Main.noCwdFix = true;
				#if UPDATE_CHECKING
				case "-no-update-check":
					funkin.backend.system.updating.UpdateUtil.disabled = true;
				#end
				case "-livereload":
					// do nothing
				case "-v" | "-verbose" | "--verbose":
					Main.verbose = true;
				default:
					Sys.println('Unknown command "${cmd[i]}"');
			}
			i++;
		}
	}
}
#end