unit uProdutoService;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uProdutoDTO, uProdutoModel, uProdutoRepository, uEnderecoModel, uLogger;

type
  TResultadoConsultarProduto = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TConsultarProdutoResponseDTO;
  end;

  TResultadoConsultarProdutosPorEndereco = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TConsultarProdutosPorEnderecoResponseDTO;
  end;

  { TProdutoService }
  TProdutoService = class
  private
    FRepository: TProdutoRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function ConsultarProduto(const ADados: TConsultarProdutoDTO; const ACorrelationId: string): TResultadoConsultarProduto;
    function ConsultarProdutosPorEndereco(const ADados: TConsultarProdutosPorEnderecoDTO; const ACorrelationId: string): TResultadoConsultarProdutosPorEndereco;
  end;

implementation

constructor TProdutoService.Create;
begin
  inherited Create;
  FRepository := TProdutoRepository.Create;
end;

destructor TProdutoService.Destroy;
begin
  FRepository.Free;
  inherited Destroy;
end;

function TProdutoService.ConsultarProduto(const ADados: TConsultarProdutoDTO;
  const ACorrelationId: string): TResultadoConsultarProduto;
var
  CodEndLimpo, CodBarrasLimpo: string;
  Produto: TProdutoModel;
begin
  Result := Default(TResultadoConsultarProduto);
  Result.Sucesso := False;

  if ADados.CodLoja <= 0 then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'LOJA_INVALIDA';
    Result.MensagemErro := 'Codigo da loja invalido.';
    Exit;
  end;

  CodEndLimpo := Trim(ADados.CodigoEnderecamento);
  CodBarrasLimpo := Trim(ADados.CodigoBarras);
  if (CodEndLimpo = '') and (CodBarrasLimpo = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'Informe codigoEnderecamento ou codigoBarras.';
    Exit;
  end;

  Produto := FRepository.ConsultarPorCodigo(ADados.CodLoja, CodEndLimpo, CodBarrasLimpo, ACorrelationId);
  try
    if Produto = nil then
    begin
      TLogger.Aviso(Format('ProdutoService: produto nao encontrado (loja=%d, codEnd="%s", barras="%s").',[ADados.CodLoja, CodEndLimpo, CodBarrasLimpo]), ACorrelationId);
      Result.HttpStatus := 404;
      Result.CodigoErro := 'PRODUTO_NAO_ENCONTRADO';
      Result.MensagemErro := 'Produto nao encontrado.';
      Exit;
    end;

    // Produto encontrado, mas sem endereco vinculado no ERP/CONF_ENDERECOS
    if (Trim(Produto.Bloco) = '') and (Trim(Produto.Rua) = '') and (Trim(Produto.Platel) = '') and (Trim(Produto.Andar) = '') and(Produto.Endereco = nil) then
    begin
      TLogger.Aviso(Format('ProdutoService: produto %d (loja=%d) sem endereco vinculado.',[Produto.Codigo, ADados.CodLoja]), ACorrelationId);
      Result.HttpStatus := 422;
      Result.CodigoErro := 'PRODUTO_SEM_ENDERECO';
      Result.MensagemErro := 'Produto nao possui endereco cadastrado no ERP.';
      Exit;
    end;

    TLogger.Info(Format('ProdutoService: produto %d consultado (loja=%d, qtd=%.2f).',[Produto.Codigo, ADados.CodLoja, Produto.QuantidadeTotalDisponivel]), ACorrelationId);

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    // Transfere posse para o DTO de resposta (Controller libera no finally)
    Result.Resposta.Produto := Produto;
    Produto := nil;
  finally
    Produto.Free;
  end;
end;

function TProdutoService.ConsultarProdutosPorEndereco(
  const ADados: TConsultarProdutosPorEnderecoDTO;
  const ACorrelationId: string): TResultadoConsultarProdutosPorEndereco;
var
  EtiquetaLimpa: string;
  Endereco: TEnderecoModel;
  Produtos: TListaProdutosModel;
  I: Integer;
begin
  Result := Default(TResultadoConsultarProdutosPorEndereco);
  Result.Sucesso := False;

  if ADados.CodLoja <= 0 then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'LOJA_INVALIDA';
    Result.MensagemErro := 'Codigo da loja invalido.';
    Exit;
  end;

  EtiquetaLimpa := Trim(ADados.CodigoEtiqueta);
  if (ADados.IdEndereco <= 0) and (EtiquetaLimpa = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'Informe idEndereco ou codigoEtiqueta.';
    Exit;
  end;

  Produtos := nil;
  Endereco := FRepository.BuscarEnderecoPorIdOuEtiqueta(
    ADados.CodLoja, ADados.IdEndereco, EtiquetaLimpa, ACorrelationId);
  try
    if Endereco = nil then
    begin
      TLogger.Aviso(Format('ProdutoService: endereco nao encontrado (loja=%d, idEndereco=%d, etiqueta="%s").',
        [ADados.CodLoja, ADados.IdEndereco, EtiquetaLimpa]), ACorrelationId);
      Result.HttpStatus := 404;
      Result.CodigoErro := 'ENDERECO_NAO_ENCONTRADO';
      Result.MensagemErro := 'Endereco nao encontrado.';
      Exit;
    end;

    Produtos := FRepository.ListarProdutosPorEndereco(ADados.CodLoja, Endereco, ACorrelationId);

    TLogger.Info(Format('ProdutoService: endereco %d (%s) consultado com %d produto(s) (loja=%d).',
      [Endereco.Codigo, Endereco.CodigoEtiqueta, Length(Produtos), ADados.CodLoja]), ACorrelationId);

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    // Transfere posse para o DTO de resposta (Controller libera no finally)
    Result.Resposta.Endereco := Endereco;
    Result.Resposta.Produtos := Produtos;
    Endereco := nil;
    Produtos := nil;
  finally
    Endereco.Free;
    for I := 0 to High(Produtos) do
      Produtos[I].Free;
  end;
end;

end.
