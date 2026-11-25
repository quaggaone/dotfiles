{ config, lib, ... }:

# The Obsidian connector, defined once for every MCP client.
#
# Published as a read-only option: client modules read
# config.obsidian.mcp and write it into their own config files, adding
# what only that client understands. readOnly means this module is the
# only place allowed to define it.
{
  options.obsidian.mcp = lib.mkOption {
    type = lib.types.attrs;
    readOnly = true;
    description = "Obsidian Local REST API MCP connector: cert, url, tokenPath and the client server entry.";
  };

  config = {
    sops.secrets.obsidian-local-api-key = {
      sopsFile = ../secrets/obsidian.yaml;
      key = "api-key";
    };

    obsidian.mcp = rec {
      cert = ./local-api-ca.pem;
      url = "https://127.0.0.1:27124/mcp/";

      # Computed by sops-nix from the declaration above, so it follows any
      # change to where secrets are decrypted.
      tokenPath = config.sops.secrets.obsidian-local-api-key.path;

      # Every client gets the stdio bridge. Claude Desktop only validates
      # stdio entries, and no client has a per-entry way to trust the
      # plugin's self-signed CA over native HTTP; the bridge's env block
      # does. Same shape everywhere beats several mechanisms.
      #
      # Pinned to @latest by choice: upstream moves fast, so a connector
      # that breaks with no config change on this side is an upstream change.
      #
      # The token stays a @TOKEN@ placeholder so the secret never lands in
      # the nix store; each writer substitutes it from tokenPath at
      # activation time.
      server = {
        command = "npx";
        args = [ "-y" "mcp-remote@latest" url "--transport" "http-only" "--header" "Authorization: Bearer @TOKEN@" ];
        env.NODE_EXTRA_CA_CERTS = "${cert}";
      };
    };
  };
}
