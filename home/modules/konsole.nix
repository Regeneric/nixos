{ config, lib, ... }:

{
  programs.konsole = {
    enable = lib.mkDefault true;
    defaultProfile = lib.mkDefault "hkk";
    
    extraConfig = {
      KonsoleWindow = {
        RemoveWindowTitleBarAndFrame   = lib.mkDefault true;
        FocusFollowsMouse              = lib.mkDefault false;
        ShowWindowTitleOnTitleBar      = lib.mkDefault true;
        AllowMenuAccelerators          = lib.mkDefault false;
        RememberWindowSize             = lib.mkDefault false;
        UseSingleInstance              = lib.mkDefault false;
        ForceNewTabs                   = lib.mkDefault false;
        ShowProgressInTaskBar          = lib.mkDefault true;
        EnableSecuritySensitiveDBusAPI = lib.mkDefault true;
        ListenForZModemTerminalCodes   = lib.mkDefault false;
      };
      TabBar = {
        TabBarPosition              = lib.mkDefault "Top";
        TabBarVisibility            = lib.mkDefault "AlwaysHideTabBar";
        NewTabButton                = lib.mkDefault false;
        CloseTabButton              = lib.mkDefault "OnEachTab";
        CloseTabOnMiddleMouseButton = lib.mkDefault true;
        ExpandTabWidth              = lib.mkDefault false;
        NewTabBehavior              = lib.mkDefault "PutNewTabAtTheEnd";
        TabBarStyleSheet            = lib.mkDefault "QTabBar::tab { min-width: 2em ; max-width: 25em }";
        TabBarUseUserStyleSheet     = lib.mkDefault false;
        TabBarUserStyleSheetFile    = lib.mkDefault "";
        SearchTabsButton            = lib.mkDefault "HideSearchTabsButton";
        ShowContainerTabColor       = lib.mkDefault true;
        ShowContainerStatusBar      = lib.mkDefault true;
      };
      SearchSettings = {
        SearchCaseSensitive    = lib.mkDefault false;
        SearchRegExpression    = lib.mkDefault true;
        SearchHighlightMatches = lib.mkDefault true;
        SearchReverseSearch    = lib.mkDefault false;
        SearchNoWrap           = lib.mkDefault true;
      };
      SplitView = {
        SplitViewVisibility = lib.mkDefault "ShowSplitHeaderWhenNeeded";
        SplitDragHandleSize = lib.mkDefault "SplitDragHandleMedium";
      };
      LightDarkTheme = {
        SyncProfileWithSystemTheme = lib.mkDefault false;
        LightThemeProfile          = lib.mkDefault "hkk";
        DarkThemeProfile           = lib.mkDefault "hkk";
      };
      ThumbnailsSettings = {
        EnableThumbnails = lib.mkDefault true;
        ThumbnailSize    = lib.mkDefault 128;
        ThumbnailShift   = lib.mkDefault true;
        ThumbnailAlt     = lib.mkDefault false;
        ThumbnailCtrl    = lib.mkDefault false; 
      };
      PrintOptions = {
        PrinterFriendly = lib.mkDefault true;
        ScaleOutput     = lib.mkDefault false;
      };
    };

    profiles.hkk = {
      font = {
        name = lib.mkDefault "JetBrainsMono Nerd Font Mono";
        size = lib.mkDefault 11;
      };
      colorScheme = lib.mkDefault "Breeze";
      extraConfig = {
        General = {
          Directory                = lib.mkDefault config.home.homeDirectory;
          LocalTabTitleFormat      = lib.mkDefault "%d : %n";
          RemoteTabTitleFormat     = lib.mkDefault "(%u) %H";
          StartInCurrentSessionDir = lib.mkDefault true;
          TerminalColumns          = lib.mkDefault 155;   # TBC
          TerminalRows             = lib.mkDefault 40;    # TBC
          TerminalMargin           = lib.mkDefault 2;     # TBC
          TerminalCenter           = lib.mkDefault true;
          ShowTerminalSizeHint     = lib.mkDefault true;
          DimWhenInactive          = lib.mkDefault false;
          InvertSelectionColors    = lib.mkDefault false;
          Icon                     = lib.mkDefault "computer";
          Environment              = lib.mkDefault "TERM=xterm-256color, COLORTERM=truecolor";
          SilenceSeconds           = lib.mkDefault 10;
          SemanticHints            = lib.mkDefault 1;
          SemanticUpDown           = lib.mkDefault true;
          SemanticInputClick       = lib.mkDefault true;
          InheritContainerContext  = lib.mkDefault false;
          ContainerName            = lib.mkDefault "";
        };
        Appearance = {
          AntiAliasFonts             = lib.mkDefault true;
          BoldIntense                = lib.mkDefault true;
          LineSpacing                = lib.mkDefault 0;    # TBC
          TabColor                   = lib.mkDefault "";
          TabActivityColor           = lib.mkDefault "";
          DimmValue                  = lib.mkDefault 0;
          BorderWhenActive           = lib.mkDefault true;
          FocusBorderColor           = lib.mkDefault "128,128,128";
          FontHinting                = lib.mkDefault false;
          UseFontLineChararacters    = lib.mkDefault false;
          UseFontBrailleChararacters = lib.mkDefault false;
          WordMode                   = lib.mkDefault true;
          WordModeAttr               = lib.mkDefault false;
          WordModeAscii              = lib.mkDefault true;
          WordModeBrahmic            = lib.mkDefault false;
          WordModeCoding             = lib.mkDefault false;
          IgnoreWcWidth              = lib.mkDefault false;
        };
        Scrolling = {
          HistoryMode            = lib.mkDefault 1;
          HistorySize            = lib.mkDefault 10000;
          ScrollBarPosition      = lib.mkDefault 2;
          ScrollFullPage         = lib.mkDefault false;
          HighlightScrolledLines = lib.mkDefault true;
          ReflowLines            = lib.mkDefault false;
          MarkerColor            = lib.mkDefault "196,128,128";
          MarkerSize             = lib.mkDefault 2;
          SearchLineColor        = lib.mkDefault "128,128,0";
          SearchLineOpacity      = lib.mkDefault 15;
        };
        "Cursor Options" = {
          CursorShape           = lib.mkDefault 2;
          UseCustomCursorColor  = lib.mkDefault false;
          CustomCursorColor     = lib.mkDefault "255,255,255";
          CustomCursorTextColor = lib.mkDefault "0,0,0";
        };
        "Terminal Features" = {
          BlinkingCursorEnabled  = lib.mkDefault true;
          AnimatingCursorEnabled = lib.mkDefault false;
          BlinkingTextEnabled    = lib.mkDefault true;
          FlowControlEnabled     = lib.mkDefault false;
          BidiRenderingEnabled   = lib.mkDefault true;
          BidiLineLTR            = lib.mkDefault true;
          BidiTableDirOverride   = lib.mkDefault false;
          BellMode               = lib.mkDefault 0;
          VerticalLine           = lib.mkDefault false;
          VerticalLineAtChar     = lib.mkDefault 80;
          UrlHintsModifiers      = lib.mkDefault "0";    # Shift
          ReverseUrlHints        = lib.mkDefault false;
          PeekPrimaryKeySequence = lib.mkDefault "";
          AutoSaveInterval       = lib.mkDefault 10000;
          KittyKeyboardEnabled   = lib.mkDefault true;
        };
        "Interaction Options" = {
          AutoCopySelectedText             = lib.mkDefault true;
          CopyTextAsHTML                   = lib.mkDefault false;
          ClearSelectionOnCopy             = lib.mkDefault false;
          MouseWheelZoomEnabled            = lib.mkDefault true;
          MiddleClickPasteMode             = lib.mkDefault 0;
          RightClickPasteMode              = lib.mkDefault 0;
          UnderlineLinksEnabled            = lib.mkDefault true;
          UnderlineFilesEnabled            = lib.mkDefault true;
          OpenLinksByDirectClickEnabled    = lib.mkDefault false;
          TrimLeadingSpacesInSelectedText  = lib.mkDefault true;
          TrimTrailingSpacesInSelectedText = lib.mkDefault true;
          WordCharacters                   = lib.mkDefault ":@-./_~?&=%+#";
          AllowMouseTracking               = lib.mkDefault true;
          TripleClickMode                  = lib.mkDefault 0;
          CtrlRequiredForDrag              = lib.mkDefault false;
          DropUrlsAsText                   = lib.mkDefault true;
          AlternateScrolling               = lib.mkDefault true;
          AllowEscapedLinks                = lib.mkDefault false;
          EscapedLinksSchema               = "http://;https://;file://";
          ColorFilterEnabled               = lib.mkDefault true;
          TextEditorCmd                    = lib.mkDefault 6;
          TextEditorCmdCustom              = lib.mkDefault "konsole -e vim +\"call cursor(LINE,COLUMN)\" PATH";
        };
        Keyboard = {
          KeyBindings = lib.mkDefault "default";
        };
        "Encoding Options" = {
          DefaultEncoding = lib.mkDefault "";
        };
        "Badge Options" = {
          BadgeEnabled      = false;
          BadgeText         = lib.mkDefault "hkk";
          BadgeColor        = lib.mkDefault "128,0,128";
          BadgeFontFamily   = lib.mkDefault "JetBrains Mono";
          BadgeFontSize     = lib.mkDefault 12;
          BadgeTextOnly     = lib.mkDefault false;
          BadgeTransparency = lib.mkDefault 180;
        };
      };
    };
  };
}
