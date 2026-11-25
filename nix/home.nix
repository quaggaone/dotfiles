{ pkgs, username, ... }:

{
  imports = [ ./obsidian ./claude ./chatgpt ];

  home.username = username;
  home.homeDirectory = "/Users/${username}";

  home.packages = [ pkgs.git ];

  sops.age.keyFile = "/Users/${username}/.config/sops/age/keys.txt";

  home.stateVersion = "26.05";
}
