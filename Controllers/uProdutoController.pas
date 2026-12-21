unit uProdutoController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Horse,
  uProdutoDTO, uProdutoService,
  uAuthMiddleware, uJwtService, uJsonUtils, uErrorMiddleware;

procedure GetConsultarProduto(Req: THorseRequest; Res: THorseResponse);
procedure GetConsultarProdutosPorEndereco(Req: THorseRequest; Res: THorseResponse);

implementation

function ObterCodLojaRequisicao(Req: THorseRequest): Integer;
var
  LojaStr: string;
  LojaInt: Integer;
  Contexto: TContextoUsuario;
begin
  Result := 0;
  LojaStr := Trim(Req.Headers['X-Loja-Id']);
  if LojaStr = '' then
    LojaStr := Trim(Req.Query['loja']);
  if (LojaStr <> '') and TryStrToInt(LojaStr, LojaInt) then
    Result := LojaInt;

  if Result <= 0 then
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto <> nil then
      Result := Contexto.Loja;
  end;
end;

procedure GetConsultarProduto(Req: THorseRequest; Res: THorseResponse);
var
  Service: TProdutoService;
  Dto: TConsultarProdutoDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoConsultarProduto;
  CorrelationId, LojaStr: string;
  LojaInt: Integer;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto := Default(TConsultarProdutoDTO);

  Dto.CodigoEnderecamento := Trim(Req.Query['codigoEnderecamento']);
  Dto.CodigoBarras := Trim(Req.Query['codigoBarras']);

  LojaStr := Trim(Req.Headers['X-Loja-Id']);
  if LojaStr = '' then
    LojaStr := Trim(Req.Query['loja']);
  if (LojaStr <> '') and TryStrToInt(LojaStr, LojaInt) then
    Dto.CodLoja := LojaInt;

  if Dto.CodLoja <= 0 then
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto <> nil then
      Dto.CodLoja := Contexto.Loja;
  end;

  Resultado := Default(TResultadoConsultarProduto);
  Service := TProdutoService.Create;
  try
    Resultado := Service.ConsultarProduto(Dto, CorrelationId);
    if Resultado.Sucesso then
      EnviarJson(Res, Resultado.HttpStatus, ConsultarProdutoResponseParaJson(Resultado.Resposta))
    else
      EnviarJson(Res, Resultado.HttpStatus,
        CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
  finally
    Resultado.Resposta.Produto.Free;
    Service.Free;
  end;
end;

procedure GetConsultarProdutosPorEndereco(Req: THorseRequest; Res: THorseResponse);
var
  Service: TProdutoService;
  Dto: TConsultarProdutosPorEnderecoDTO;
  Resultado: TResultadoConsultarProdutosPorEndereco;
  CorrelationId, IdEndStr: string;
  IdEndInt: Int64;
  I: Integer;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto := Default(TConsultarProdutosPorEnderecoDTO);

  Dto.CodLoja := ObterCodLojaRequisicao(Req);
  Dto.CodigoEtiqueta := Trim(Req.Query['codigoEtiqueta']);
  IdEndStr := Trim(Req.Query['idEndereco']);
  if (IdEndStr <> '') and TryStrToInt64(IdEndStr, IdEndInt) then
    Dto.IdEndereco := IdEndInt;

  Resultado := Default(TResultadoConsultarProdutosPorEndereco);
  Service := TProdutoService.Create;
  try
    Resultado := Service.ConsultarProdutosPorEndereco(Dto, CorrelationId);
    if Resultado.Sucesso then
      EnviarJson(Res, Resultado.HttpStatus, ConsultarProdutosPorEnderecoResponseParaJson(Resultado.Resposta))
    else
      EnviarJson(Res, Resultado.HttpStatus,
        CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
  finally
    Resultado.Resposta.Endereco.Free;
    for I := 0 to High(Resultado.Resposta.Produtos) do
      Resultado.Resposta.Produtos[I].Free;
    Service.Free;
  end;
end;

end.
