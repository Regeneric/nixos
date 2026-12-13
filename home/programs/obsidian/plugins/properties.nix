{ lib, ... }:

{
  programs.obsidian.defaultSettings = {
    app.propertiesInDocument = lib.mkDefault "visible";

    extraFiles."types.json".text = lib.mkDefault (builtins.toJSON {
      types = {
        aliases      = "aliases";
        cssclasses   = "multitext";
        tags         = "tags";

        title        = "text";
        type         = "text";
        status       = "text";
        project      = "text";
        environment  = "text";
        hostname     = "text";
        ip           = "text";
        os           = "text";
        version      = "text";
        repository   = "text";
        description  = "text";

        services     = "multitext";
        technologies = "multitext";
        dependencies = "multitext";
        related      = "multitext";

        priority     = "number";
        port         = "number";

        completed    = "checkbox";
        verified     = "checkbox";
        deprecated   = "checkbox";

        created      = "date";
        updated      = "date";
        deadline     = "date";

        started      = "datetime";
        finished     = "datetime";
      };
    });
  };
}
