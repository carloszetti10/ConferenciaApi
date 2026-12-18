unit uAuthDTO;

{$MODE DELPHI}{$H+}

interface

type
  (* DTOs de autenticacao. TODO: Ajustar campos quando o login for implementado. *)
  TLoginRequestDTO = record
    Usuario: string;
    Senha: string;
  end;

  TLoginResponseDTO = record
    AccessToken: string;
    RefreshToken: string;
    ExpiraEmSegundos: Integer;
  end;

implementation

end.
