# Temporary way in while old and new hosts coexist. Remove after the last host
# migrates, along with homelab.migrationSshPort and keys/migration.pub.
{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  inherit (config.homelab) migrationSshPort owner;
  inherit (config.homelab.tailscale) address bindOrdering;

  sshdConfig = pkgs.writeText "sshd_config-migration" ''
    ListenAddress ${address}:${toString migrationSshPort}
    HostKey /etc/ssh/ssh_host_ed25519_key
    PidFile none

    UsePAM yes
    AllowUsers ${owner.username}
    PermitRootLogin no
    AuthenticationMethods publickey
    PubkeyAcceptedAlgorithms ssh-ed25519
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    AuthorizedKeysFile /etc/ssh/migration_authorized_keys

    AllowAgentForwarding no
    AllowTcpForwarding no
    AllowStreamLocalForwarding no
    PermitTunnel no
    X11Forwarding no

    Subsystem sftp internal-sftp
  '';
in
{
  environment.etc."ssh/migration_authorized_keys" = {
    source = "${self}/keys/migration.pub";
    mode = "0444";
  };

  # No firewall rule: tailscale0 is already trusted, and nothing else may reach it.
  systemd.services.sshd-migration = lib.recursiveUpdate bindOrdering {
    description = "Temporary SSH listener for the fleet migration";
    wantedBy = [ "multi-user.target" ];
    after = bindOrdering.after ++ [ "sshd-keygen.service" ];
    # A switch run over this listener must not drop its own session.
    stopIfChanged = false;
    serviceConfig = {
      ExecStart = "${lib.getExe' config.services.openssh.package "sshd"} -D -e -f ${sshdConfig}";
      KillMode = "process";
      Restart = "always";
    };
  };
}
