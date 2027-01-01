package funkin.backend.system.framerate;

#if ONLINE_ENABLED

import funkin.backend.system.macros.StringMacro;
import funkin.online.Online;
import funkin.online.OnlineAuth;
import funkin.online.OnlineClient;

class NetworkInfo extends FramerateCategory {
	public function new() {
		super("Network Info");
		visible = Options.fpsCounterNetwork;
	}

	public override function __enterFrame(t:Float) {
		if (alpha <= 0.05 || !visible) return;

		var buf = new StringBuf();
		if (OnlineClient.connecting) {
			StringMacro.addLine(buf, 'Status: Connecting...');
		} else if (Online.isConnected() && OnlineClient.room != null) {
			var state = Online.getRoomState();
			var self = Online.getSelf();
			StringMacro.addLine(buf, 'Status: Connected');
			StringMacro.addLine(buf, '\nServer: ' + (OnlineClient.address != null ? OnlineClient.address : OnlineClient.getDefaultServer()));
			StringMacro.addLine(buf, '\nRoom: ' + OnlineClient.room.roomId);
			if (self != null) {
				StringMacro.addLine(buf, '\nSelf: ' + self.name + ' | Side: ' + (self.bfSide ? 'BF' : 'DAD') + ' | Host: ' + (Online.isHost() ? 'Yes' : 'No'));
				StringMacro.addLine(buf, '\nPing: ' + self.ping + 'ms | Players: ' + Online.getPlayerCount());
			} else {
				StringMacro.addLine(buf, '\nPlayers: ' + Online.getPlayerCount());
			}
			if (state != null) {
				StringMacro.addLine(buf, '\nRoom State: ' + (state.isStarted ? 'Started' : 'Lobby'));
				if (state.folder != null && state.folder != "")
					StringMacro.addLine(buf, ' | Song: ' + state.folder);
				if (state.modDir != null && state.modDir != "")
					StringMacro.addLine(buf, ' | Mod: ' + state.modDir);
			}
		} else {
			StringMacro.addLine(buf, 'Status: Disconnected');
			StringMacro.addLine(buf, '\nServer: ' + OnlineClient.getDefaultServer());
		}

		if (OnlineClient.isCodenameServer()) {
			var accName:String = OnlineAuth.getDisplayName();
			if (accName != null && accName != "")
				StringMacro.addLine(buf, '\nAccount: ' + accName + (OnlineAuth.role != null && OnlineAuth.role != "" ? ' (' + OnlineAuth.role + ')' : ''));
			else
				StringMacro.addLine(buf, '\nAccount: Not logged in');
		}

		_text = buf.toString();
		this.text.text = _text;
		super.__enterFrame(t);
	}
}
#end
