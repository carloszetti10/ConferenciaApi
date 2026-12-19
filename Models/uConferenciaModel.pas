
unit uConferenciaModel;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Contnrs, uConferenciaItemModel;

type

  { TConferenciaModel }

  TConferenciaModel = class
  private
    FCodigo: Int64;
    FCodOperacaoApp: string;
    FTokenNota: string;
    FCodLoja: Int64;
    FNumeroNF: string;
    FStatus: string;

    FUsuarioInicio: Int64;
    FUsuarioTermino: Int64;
    FUsuarioLiberacao: Int64;

    FDataInicio: TDateTime;
    FDataTermino: TDateTime;
    FDataLiberacao: TDateTime;

    FJustificativaLiberacao: string;
    FDataCadastro: TDateTime;

    FItens: TObjectList;
  public
    property Codigo: Int64 read FCodigo write FCodigo;
    property CodOperacaoApp: string read FCodOperacaoApp write FCodOperacaoApp;
    property TokenNota: string read FTokenNota write FTokenNota;
    property CodLoja: Int64 read FCodLoja write FCodLoja;
    property NumeroNF: string read FNumeroNF write FNumeroNF;
    property Status: string read FStatus write FStatus;

    property UsuarioInicio: Int64 read FUsuarioInicio write FUsuarioInicio;
    property UsuarioTermino: Int64 read FUsuarioTermino write FUsuarioTermino;
    property UsuarioLiberacao: Int64 read FUsuarioLiberacao write FUsuarioLiberacao;

    property DataInicio: TDateTime read FDataInicio write FDataInicio;
    property DataTermino: TDateTime read FDataTermino write FDataTermino;
    property DataLiberacao: TDateTime read FDataLiberacao write FDataLiberacao;

    property JustificativaLiberacao: string read FJustificativaLiberacao write FJustificativaLiberacao;
    property DataCadastro: TDateTime read FDataCadastro write FDataCadastro;
    property Itens: TObjectList read FItens write FItens;


    constructor Create;
    destructor Destroy; override;
  end;

implementation

{ TConferenciaModel }

constructor TConferenciaModel.Create;
begin
  inherited Create;
  FItens := TObjectList.Create(True);
end;

destructor TConferenciaModel.Destroy;
begin
  FItens.Free;
  inherited Destroy;
end;

end.

