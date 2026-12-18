unit uTesteFluxoRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uDatabase, uLogger;

type
  TResultadoTesteBanco = record
    Conectado: Boolean;
    Mensagem: string;
  end;

  (*
    Repositorio exclusivo da rota de demonstracao de fluxo.
    Executa apenas "SELECT 1 AS OK" via TConexaoBanco/TZQuery (sem depender de tabelas do ERP).
  *)
  TTesteFluxoRepository = class
  public
    function ExecutarTesteBanco(const ACorrelationId: string): TResultadoTesteBanco;
  end;

implementation

function TTesteFluxoRepository.ExecutarTesteBanco(const ACorrelationId: string): TResultadoTesteBanco;
var
  MsgErro: string;
begin
  TLogger.Info('Repository (uTesteFluxoRepository): testando conexao exclusiva com ZeosLib...', ACorrelationId);
  Result.Conectado := TConexaoBanco.TestarConexao(MsgErro, ACorrelationId);
  if Result.Conectado then
  begin
    Result.Mensagem := 'SELECT 1 executado com sucesso no SQL Server.';
    TLogger.Info('Repository (uTesteFluxoRepository): banco respondeu com sucesso.', ACorrelationId);
  end
  else
  begin
    Result.Mensagem := 'Banco indisponivel ou nao configurado: ' + MsgErro;
    TLogger.Aviso('Repository (uTesteFluxoRepository): ' + Result.Mensagem, ACorrelationId);
  end;
end;

end.
