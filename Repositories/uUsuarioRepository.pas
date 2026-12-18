unit uUsuarioRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uLogger, uUsuarioModel;

type
  EMapeamentoBancoPendente = class(Exception);

  (*
    Repositorio de usuarios, lojas e permissoes.
    IMPORTANTE: A estrutura real das tabelas do ERP Nortesys ainda precisa ser mapeada.
    NAO inventar nomes de tabelas ou colunas.
    Os metodos sao virtuais para permitir testes unitarios isolados com repositorio mockado.
  *)
  TUsuarioRepository = class
  public
    function BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel; virtual;
    function BuscarPermissoesUsuario(ACodigoUsuario, ACodigoLoja: Integer;
      const ACorrelationId: string): TStringArray; virtual;
    function UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
      const ACorrelationId: string): Boolean; virtual;
    function BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
      out ADadosLoja: TDadosLojaModel): Boolean; virtual;
  end;

implementation

function TUsuarioRepository.BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel;
begin
  Result := nil;
  // TODO: Mapear tabela/colunas reais de usuarios do ERP Nortesys antes de habilitar a consulta.
  // Usar TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada (WHERE <coluna_login> = :LOGIN).
  TLogger.Aviso('UsuarioRepository.BuscarPorLogin: mapeamento da tabela de usuarios do ERP pendente (login="' +
    ALogin + '").', ACorrelationId);
  raise EMapeamentoBancoPendente.Create(
    'Consulta de usuarios ainda nao mapeada para a tabela real do ERP.');
end;

function TUsuarioRepository.BuscarPermissoesUsuario(ACodigoUsuario, ACodigoLoja: Integer;
  const ACorrelationId: string): TStringArray;
begin
  // Inicializa explicitamente o array dinamico vazio antes de SetLength
  Result := nil;
  SetLength(Result, 0);
  // TODO: Mapear tabela/colunas reais de permissoes do ERP Nortesys usando consulta parametrizada.
  TLogger.Aviso(Format('UsuarioRepository.BuscarPermissoesUsuario: mapeamento pendente (usuario=%d, loja=%d).',
    [ACodigoUsuario, ACodigoLoja]), ACorrelationId);
end;

function TUsuarioRepository.UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
  const ACorrelationId: string): Boolean;
begin
  Result := False;
  // TODO: Mapear tabela/colunas reais de vinculo usuario x loja do ERP Nortesys.
  TLogger.Aviso(Format('UsuarioRepository.UsuarioPossuiAcessoLoja: mapeamento pendente (usuario=%d, loja=%d).',
    [ACodigoUsuario, ACodigoLoja]), ACorrelationId);
end;

function TUsuarioRepository.BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
  out ADadosLoja: TDadosLojaModel): Boolean;
begin
  Result := False;
  ADadosLoja := Default(TDadosLojaModel);
  // TODO: Mapear tabela/colunas reais de loja e configuracao exigirConferenciaNfEntrada do ERP Nortesys.
  // Nao definir exigirConferenciaNfEntrada artificialmente.
  TLogger.Aviso(Format('UsuarioRepository.BuscarDadosLoja: mapeamento da tabela de lojas pendente (loja=%d).',
    [ACodigoLoja]), ACorrelationId);
  raise EMapeamentoBancoPendente.Create(
    'Consulta de dados da loja ainda nao mapeada para a tabela real do ERP.');
end;

end.
