{ lib, pkgs, ... }:

{
  pkg    = pkgs.obsidianPlugins.dataview;
  enable = lib.mkDefault true;

  settings = {
    enableInlineDataview                  = lib.mkDefault true;
    enableDataviewJs                      = lib.mkDefault false;
    enableInlineDataviewJs                = lib.mkDefault false;
    inlineQueryPrefix                     = lib.mkDefault "=";
    inlineJsQueryPrefix                   = lib.mkDefault "$=";
    inlineQueriesInCodeblocks             = lib.mkDefault false;
    dataviewJsKeyword                     = lib.mkDefault "dataviewjs";

    renderNullAs                          = lib.mkDefault "\\-";
    warnOnEmptyResult                     = lib.mkDefault true;
    showResultCount                       = lib.mkDefault true;
    tableIdColumnName                     = lib.mkDefault "File";
    tableGroupColumnName                  = lib.mkDefault "Group";
    maxRecurisveRenderDepth               = lib.mkDefault 4;
    prettyRenderInlineFields              = lib.mkDefault true;
    prettyRenderInlineFieldsInLivePreview = lib.mkDefault true;

    refreshEnabled                        = lib.mkDefault true;
    refreshInterval                       = lib.mkDefault 2500;

    defaultDateFormat                     = lib.mkDefault "yyyy-MM-dd";
    defaultDateTimeFormat                 = lib.mkDefault "yyyy-MM-dd HH:mm:ss";

    taskCompletionTracking                = lib.mkDefault true;
    taskCompletionUseEmojiShorthand       = lib.mkDefault false;
    taskCompletionText                    = lib.mkDefault "completion";
    taskCompletionDateFormat              = lib.mkDefault "yyyy-MM-dd";
    recursiveSubTaskCompletion            = lib.mkDefault false;

    allowHtml                             = lib.mkDefault true; 
  };
}
