unit uTrasacao;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase;

type
  TTransacao = class
  private
    FBanco: TConexaoBanco;
    FCorrelationId: string;
  public
    constructor Create(const ACorrelationId: string = '');
    destructor Destroy; override;

    procedure Iniciar;
    procedure Commit;
    procedure Rollback;
    function EmTransacao: Boolean;
    function CriarQuery(const ASql: string = ''): TZQuery;

    property Banco: TConexaoBanco read FBanco;
  end;

implementation

constructor TTransacao.Create(const ACorrelationId: string);
begin
  inherited Create;
  FCorrelationId := ACorrelationId;
  FBanco := TConexaoBanco.Create(FCorrelationId);
end;

destructor TTransacao.Destroy;
begin
  // TConexaoBanco.Destroy ja garante rollback automatico se ainda estiver em transacao
  FreeAndNil(FBanco);
  inherited Destroy;
end;

procedure TTransacao.Iniciar;
begin
  FBanco.IniciarTransacao;
end;

procedure TTransacao.Commit;
begin
  FBanco.ConfirmarTransacao;
end;

procedure TTransacao.Rollback;
begin
  FBanco.DesfazerTransacao;
end;

function TTransacao.EmTransacao: Boolean;
begin
  Result := FBanco.EmTransacao;
end;

function TTransacao.CriarQuery(const ASql: string): TZQuery;
begin
  Result := FBanco.CriarQuery(ASql);
end;

end.
