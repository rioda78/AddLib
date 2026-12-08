object Form1: TForm1
  Left = 0
  Top = 0
  Caption = 'AddLib - Tambah Library Path Delphi'
  ClientHeight = 720
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object SplitterBottom: TSplitter
    Left = 0
    Top = 357
    Width = 1000
    Height = 7
    Cursor = crVSplit
    Align = alBottom
    ExplicitTop = 200
  end
  object PanelHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 156
    Align = alTop
    BevelOuter = bvNone
    Padding.Left = 8
    Padding.Top = 8
    Padding.Right = 8
    Padding.Bottom = 4
    TabOrder = 0
    object LabelVersion: TLabel
      Left = 8
      Top = 8
      Width = 160
      Height = 15
      Caption = 'Versi Delphi / RAD Studio'
    end
    object LabelRegistryPath: TLabel
      Left = 8
      Top = 54
      Width = 832
      Height = 15
      Anchors = [akLeft, akTop, akRight]
      Caption = 'Registry:'
      EllipsisPosition = epEndEllipsis
    end
    object LabelIdeWarning: TLabel
      Left = 8
      Top = 72
      Width = 984
      Height = 32
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clMaroon
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      WordWrap = True
    end
    object LabelIntegrityWarning: TLabel
      Left = 8
      Top = 106
      Width = 984
      Height = 44
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clMaroon
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      WordWrap = True
    end
    object ComboDelphiVersion: TComboBox
      Left = 8
      Top = 26
      Width = 420
      Height = 23
      Style = csDropDownList
      TabOrder = 0
      OnChange = ComboDelphiVersionChange
    end
    object ButtonRefresh: TButton
      Left = 434
      Top = 25
      Width = 90
      Height = 25
      Caption = 'Segarkan'
      TabOrder = 1
      OnClick = ButtonRefreshClick
    end
  end
  object PanelFolder: TPanel
    Left = 0
    Top = 118
    Width = 1000
    Height = 88
    Align = alTop
    BevelOuter = bvNone
    Padding.Left = 8
    Padding.Top = 4
    Padding.Right = 8
    Padding.Bottom = 4
    TabOrder = 1
    object LabelRootFolder: TLabel
      Left = 8
      Top = 6
      Width = 116
      Height = 15
      Caption = 'Folder akar library'
    end
    object EditRootFolder: TEdit
      Left = 8
      Top = 24
      Width = 800
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
    end
    object ButtonBrowseFolder: TButton
      Left = 814
      Top = 23
      Width = 178
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Pilih folder...'
      TabOrder = 1
      OnClick = ButtonBrowseFolderClick
    end
    object CheckSourceFoldersOnly: TCheckBox
      Left = 8
      Top = 56
      Width = 390
      Height = 17
      Caption = 'Hanya folder yang berisi berkas .pas, .inc, atau .dcu'
      TabOrder = 2
    end
    object CheckIncludeRootFolder: TCheckBox
      Left = 404
      Top = 56
      Width = 160
      Height = 17
      Caption = 'Sertakan folder akar'
      TabOrder = 3
    end
    object ButtonScanFolders: TButton
      Left = 574
      Top = 52
      Width = 90
      Height = 25
      Caption = 'Pindai'
      TabOrder = 4
      OnClick = ButtonScanFoldersClick
    end
    object ButtonCheckAllFolders: TButton
      Left = 670
      Top = 52
      Width = 120
      Height = 25
      Caption = 'Centang semua'
      TabOrder = 5
      OnClick = ButtonCheckAllFoldersClick
    end
    object ButtonUncheckAllFolders: TButton
      Left = 796
      Top = 52
      Width = 120
      Height = 25
      Caption = 'Hapus centang'
      TabOrder = 6
      OnClick = ButtonUncheckAllFoldersClick
    end
  end
  object PanelActions: TPanel
    Left = 0
    Top = 364
    Width = 1000
    Height = 356
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object PanelPlatform: TPanel
      Left = 0
      Top = 0
      Width = 360
      Height = 196
      Align = alLeft
      BevelOuter = bvNone
      Padding.Left = 8
      Padding.Top = 8
      Padding.Right = 8
      Padding.Bottom = 8
      TabOrder = 0
      object LabelPlatforms: TLabel
        Left = 8
        Top = 8
        Width = 344
        Height = 15
        Align = alTop
        Caption = 'Platform (nama kunci registry di dalam kurung)'
      end
      object PanelPlatformButtons: TPanel
        Left = 8
        Top = 128
        Width = 344
        Height = 60
        Align = alBottom
        BevelOuter = bvNone
        TabOrder = 1
        object CheckSearchPath: TCheckBox
          Left = 0
          Top = 6
          Width = 160
          Height = 17
          Caption = 'Search Path'
          TabOrder = 0
        end
        object CheckBrowsingPath: TCheckBox
          Left = 168
          Top = 6
          Width = 160
          Height = 17
          Caption = 'Browsing Path'
          TabOrder = 1
        end
        object ButtonCheckAllPlatforms: TButton
          Left = 0
          Top = 30
          Width = 120
          Height = 25
          Caption = 'Centang semua'
          TabOrder = 2
          OnClick = ButtonCheckAllPlatformsClick
        end
        object ButtonUncheckAllPlatforms: TButton
          Left = 126
          Top = 30
          Width = 120
          Height = 25
          Caption = 'Hapus centang'
          TabOrder = 3
          OnClick = ButtonUncheckAllPlatformsClick
        end
      end
      object ListPlatforms: TCheckListBox
        Left = 8
        Top = 23
        Width = 344
        Height = 105
        Align = alClient
        ItemHeight = 15
        TabOrder = 0
      end
    end
    object LabelPreview: TLabel
      Left = 360
      Top = 0
      Width = 640
      Height = 15
      Align = alTop
      Caption = '  Pratinjau'
    end
    object MemoPreview: TMemo
      Left = 360
      Top = 15
      Width = 640
      Height = 181
      Align = alClient
      ReadOnly = True
      ScrollBars = ssBoth
      TabOrder = 1
      WordWrap = False
    end
    object PanelButtons: TPanel
      Left = 0
      Top = 196
      Width = 1000
      Height = 160
      Align = alBottom
      BevelOuter = bvNone
      Padding.Left = 8
      Padding.Top = 4
      Padding.Right = 8
      Padding.Bottom = 8
      TabOrder = 2
      object LabelLog: TLabel
        Left = 8
        Top = 33
        Width = 984
        Height = 15
        Align = alTop
        Caption = 'Log'
      end
      object ButtonPreview: TButton
        Left = 8
        Top = 4
        Width = 120
        Height = 29
        Caption = 'Pratinjau'
        TabOrder = 0
        OnClick = ButtonPreviewClick
      end
      object ButtonWrite: TButton
        Left = 134
        Top = 4
        Width = 200
        Height = 29
        Caption = 'Cadangkan dan tulis'
        TabOrder = 1
        OnClick = ButtonWriteClick
      end
      object ButtonExportReg: TButton
        Left = 340
        Top = 4
        Width = 210
        Height = 29
        Caption = 'Simpan rencana ke .reg'
        TabOrder = 2
        OnClick = ButtonExportRegClick
      end
      object MemoLog: TMemo
        Left = 8
        Top = 48
        Width = 984
        Height = 104
        Align = alBottom
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 2
      end
    end
  end
  object TreeFolders: TTreeView
    Left = 0
    Top = 184
    Width = 1000
    Height = 173
    Align = alClient
    CheckBoxes = True
    HideSelection = False
    Indent = 19
    ReadOnly = True
    TabOrder = 3
    OnCheckStateChanged = TreeFoldersCheckStateChanged
  end
end
