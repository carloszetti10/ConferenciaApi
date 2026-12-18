unit uProdutoService;

{$MODE DELPHI}{$H+}

interface

uses
  uProdutoDTO, uProdutoRepository;

type
  (*
    Service de produtos.
    TODO: Implementar regras de consulta e validacao de produtos.
  *)
  TProdutoService = class
  private
    FRepository: TProdutoRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function ConsultarPorCodigoBarras(const ADados: TConsultaProdutoDTO; const ACorrelationId: string): Boolean;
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

function TProdutoService.ConsultarPorCodigoBarras(const ADados: TConsultaProdutoDTO; const ACorrelationId: string): Boolean;
begin
  Result := False;
  // TODO: Chamar FRepository.BuscarPorCodigoBarras.
end;

end.
