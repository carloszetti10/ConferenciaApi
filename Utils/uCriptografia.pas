unit uCriptografia;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils;

(*
  Estrutura preparada para utilitarios de criptografia e seguranca.
  TODO: Definir algoritmo de hash/verificacao compativel com o ERP Nortesys
  e integracao com biblioteca JWT quando o modulo de autenticacao for implementado.
*)
function MascararSegredo(const AValor: string): string;

implementation

function MascararSegredo(const AValor: string): string;
begin
  if AValor = '' then
    Result := '(vazio)'
  else
    Result := '***';
end;

end.
