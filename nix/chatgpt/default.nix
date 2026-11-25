{ config, lib, pkgs, username, ... }:

let
  inherit (config.obsidian.mcp) tokenPath;

  # The ChatGPT desktop app reads MCP servers from the Codex config, which
  # the app also writes to itself, so only the tables below are managed.
  # Write tools need an approval click in ChatGPT; reads run without one.
  servers.obsidian = config.obsidian.mcp.server //{ default_tools_approval_mode = "writes"; };

  # Deleted before the declared set is written back, so dropping a server
  # here removes it from the file instead of leaving it behind.
  managedKeys = [ "obsidian" ];

  serversJson = pkgs.writeText "chatgpt-mcp-servers.json" (builtins.toJSON servers);
  file = "/Users/${username}/.codex/config.toml";
  yq = "${pkgs.yq-go}/bin/yq";
in
{
  home.activation.chatgptMcpServers = lib.hm.dag.entryAfter [ "sops-nix" ] ''
    if [ ! -r ${lib.escapeShellArg tokenPath} ]; then
      echo "chatgpt-mcp: token missing at ${tokenPath}; refusing to write ${file}" >&2
      exit 1
    fi

    if [ -e ${lib.escapeShellArg file} ]; then
      mode=$(${pkgs.coreutils}/bin/stat -c %a ${lib.escapeShellArg file})
    else
      mode=600
      ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname ${lib.escapeShellArg file})"
      : > ${lib.escapeShellArg file}
    fi

    # yq rewrites the file in its own style (quoting, blank lines); the
    # parsed content outside the managed tables stays the same.
    tmp=$(${pkgs.coreutils}/bin/mktemp)
    TOKEN=$(${pkgs.coreutils}/bin/tr -d '\n' < ${lib.escapeShellArg tokenPath}) \
    MANAGED=${lib.escapeShellArg (builtins.toJSON managedKeys)} \
      ${yq} -p toml -o toml '
        (strenv(MANAGED) | from_json) as $managed
        | del(.mcp_servers[$managed[]])
        | .mcp_servers +=load("${serversJson}")
        | (.mcp_servers[$managed[]] | .. | select(tag == "!!str")) |= sub("@TOKEN@", strenv(TOKEN))
      ' ${lib.escapeShellArg file} > "$tmp"

    # Only install the rewrite if it parses. A truncated $tmp moved into
    # place would destroy the state the app keeps in this file.
    if ! ${yq} -p toml -e . "$tmp" >/dev/null 2>&1; then
      ${pkgs.coreutils}/bin/rm -f "$tmp"
      echo "chatgpt-mcp: refusing to install invalid TOML over ${file}" >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/chmod "$mode" "$tmp"
    ${pkgs.coreutils}/bin/mv "$tmp" ${lib.escapeShellArg file}
  '';
}
