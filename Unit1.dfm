object Form1: TForm1
  Left = 0
  Top = 0
  Caption = 'Add To LIb Delphi'
  ClientHeight = 503
  ClientWidth = 666
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 15
  object rgversi: TRadioGroup
    Left = 0
    Top = 0
    Width = 666
    Height = 65
    Align = alTop
    Caption = 'Delphi versi'
    Columns = 4
    Items.Strings = (
      '10.3'
      '10.4'
      '11'
      '12')
    TabOrder = 0
  end
  object Panel1: TPanel
    Left = 0
    Top = 130
    Width = 666
    Height = 373
    Align = alClient
    TabOrder = 1
    object Label1: TLabel
      Left = 1
      Top = 230
      Width = 664
      Height = 15
      Align = alBottom
      Caption = 'Log'
      ExplicitTop = 238
      ExplicitWidth = 20
    end
    object edalamat: TLabeledEdit
      Left = 1
      Top = 1
      Width = 664
      Height = 23
      Align = alTop
      EditLabel.Width = 38
      EditLabel.Height = 15
      EditLabel.Caption = 'Alamat'
      TabOrder = 0
      Text = ''
    end
    object mlog: TMemo
      Left = 1
      Top = 245
      Width = 664
      Height = 127
      Align = alBottom
      TabOrder = 1
    end
    object btnscan: TButton
      Left = 1
      Top = 35
      Width = 75
      Height = 25
      Caption = 'Scan'
      TabOrder = 2
      OnClick = btnscanClick
    end
    object mfolder: TMemo
      Left = 1
      Top = 103
      Width = 664
      Height = 127
      Align = alBottom
      TabOrder = 3
    end
    object btnadd: TButton
      Left = 257
      Top = 35
      Width = 75
      Height = 25
      Caption = 'Add'
      TabOrder = 4
      OnClick = btnaddClick
    end
  end
  object rgplatform: TRadioGroup
    Left = 0
    Top = 65
    Width = 666
    Height = 65
    Align = alTop
    Caption = 'Platform'
    Columns = 4
    Items.Strings = (
      'Win32'
      'Win64')
    TabOrder = 2
  end
end
